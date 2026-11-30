#!/usr/bin/env python3
"""Exercise deterministic fields in generated disc media."""

import importlib.util
import pathlib
import sys
import tempfile
import unittest


sys.dont_write_bytecode = True
generator_path = pathlib.Path(sys.argv[1]).resolve()


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise SystemExit(f"could not load {name}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


generator = load_module("schwaystation_gen_disc", generator_path)
edc_reference = load_module("schwaystation_gen_ecm", generator_path.with_name("gen_ecm.py"))

XA_SECTOR_BYTES = 2336
XA_DATA_END = 2312
XA_EDC_OFFSET = 2332


def make_sector(index, eof):
    sector = bytearray(XA_SECTOR_BYTES)
    submode = 0x64 | (0x80 if eof else 0)
    sector[:8] = bytes((7, 3, submode, 0xF5, 7, 3, submode, 0xF5))
    for offset in range(8, XA_DATA_END):
        sector[offset] = (offset * 73 + offset // 11 + index * 29 + 19) & 0xFF
    sector[XA_DATA_END:XA_EDC_OFFSET] = bytes(
        (0x31 + index * 17 + byte * 13) & 0xFF for byte in range(20)
    )
    sector[XA_EDC_OFFSET:XA_SECTOR_BYTES] = bytes((0xD0 + index * 5 + byte for byte in range(4)))
    return sector


def expected_normalized(source):
    expected = bytearray(source)
    for offset in range(0, len(expected), XA_SECTOR_BYTES):
        expected[offset + 3] = 1
        expected[offset + 7] = 1
        expected[offset + XA_DATA_END:offset + XA_EDC_OFFSET] = bytes(20)
        checksum = edc_reference.edc(expected[offset:offset + XA_EDC_OFFSET])
        expected[offset + XA_EDC_OFFSET:offset + XA_SECTOR_BYTES] = checksum.to_bytes(4, "little")
    return bytes(expected)


class MediaNormalizationTests(unittest.TestCase):
    def normalize(self, source):
        with tempfile.TemporaryDirectory(prefix="schwaystation-media-normalize-") as temporary:
            path = pathlib.Path(temporary) / "xa.xa"
            path.write_bytes(source)
            generator.normalize_generated_xa_coding(path)
            return path.read_bytes()

    def assert_rejected_without_write(self, source):
        with tempfile.TemporaryDirectory(prefix="schwaystation-media-reject-") as temporary:
            path = pathlib.Path(temporary) / "xa.xa"
            path.write_bytes(source)
            with self.assertRaises(ValueError):
                generator.normalize_generated_xa_coding(path)
            self.assertEqual(path.read_bytes(), source)

    def test_normalization_canonicalizes_padding_edc_and_preserves_payload(self):
        source = bytes(make_sector(0, False) + make_sector(1, True))
        variant = bytearray(source)
        for offset in range(0, len(variant), XA_SECTOR_BYTES):
            variant[offset + XA_DATA_END:offset + XA_EDC_OFFSET] = bytes(
                (0xA7 + byte * 7 + offset // XA_SECTOR_BYTES) & 0xFF for byte in range(20)
            )
            variant[offset + XA_EDC_OFFSET:offset + XA_SECTOR_BYTES] = bytes(
                (0x28 + byte * 31 + offset // XA_SECTOR_BYTES) & 0xFF for byte in range(4)
            )

        expected = expected_normalized(source)
        normalized = self.normalize(source)
        self.assertEqual(normalized, expected)
        self.assertEqual(self.normalize(variant), expected)
        self.assertEqual(self.normalize(normalized), normalized)

        for offset in range(0, len(source), XA_SECTOR_BYTES):
            original_sector = source[offset:offset + XA_SECTOR_BYTES]
            normalized_sector = normalized[offset:offset + XA_SECTOR_BYTES]
            self.assertEqual(normalized_sector[:3], original_sector[:3])
            self.assertEqual(normalized_sector[4:7], original_sector[4:7])
            self.assertEqual(normalized_sector[8:XA_DATA_END], original_sector[8:XA_DATA_END])
            self.assertEqual(normalized_sector[3], 1)
            self.assertEqual(normalized_sector[7], 1)
            self.assertEqual(normalized_sector[XA_DATA_END:XA_EDC_OFFSET], bytes(20))
            expected_edc = edc_reference.edc(normalized_sector[:XA_EDC_OFFSET])
            self.assertEqual(
                normalized_sector[XA_EDC_OFFSET:XA_SECTOR_BYTES], expected_edc.to_bytes(4, "little")
            )
            self.assertEqual(normalized_sector[2] & 0x80, original_sector[2] & 0x80)
            self.assertEqual(normalized_sector[6] & 0x80, original_sector[6] & 0x80)

        original_edc = normalized[XA_EDC_OFFSET:XA_SECTOR_BYTES]
        subheader_change = bytearray(source)
        subheader_change[0] = subheader_change[4] = 6
        audio_change = bytearray(source)
        audio_change[8 + 101] ^= 0x40
        for changed in (subheader_change, audio_change):
            changed_output = self.normalize(changed)
            self.assertEqual(changed_output, expected_normalized(changed))
            self.assertNotEqual(changed_output[XA_EDC_OFFSET:XA_SECTOR_BYTES], original_edc)

    def test_rejects_malformed_and_later_mismatched_sectors_without_writing(self):
        self.assert_rejected_without_write(b"")
        self.assert_rejected_without_write(bytes(XA_SECTOR_BYTES - 1))
        later_mismatch = make_sector(0, False) + make_sector(1, True)
        later_mismatch[XA_SECTOR_BYTES + 7] ^= 1
        self.assert_rejected_without_write(bytes(later_mismatch))


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]], verbosity=1)
