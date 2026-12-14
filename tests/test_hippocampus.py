import os
import tempfile
import unittest

from scripts.hippocampus import cmd_init, cmd_mark_and_archive, cmd_scan, cmd_verify, write_utf8_no_bom


class TestHippocampus(unittest.TestCase):
    def test_init_scan_archive_verify_utf8_roundtrip(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(cmd_init(tmp), 0)
            self.assertEqual(cmd_init(tmp), 0)
            sess_path = os.path.join(tmp, "sessions", "2026-07-04-1546.md")
            proj_path = os.path.join(tmp, "projects", "demo.md")
            write_utf8_no_bom(sess_path, "# Session 2026-07-04-1546\n中文测试：无乱码\n")
            write_utf8_no_bom(proj_path, "# Demo\n<!-- 最后更新: 2026-01-01 -->\n")

            self.assertEqual(cmd_scan(tmp), 0)
            self.assertEqual(cmd_mark_and_archive(tmp, ["2026-07-04-1546.md"], ["demo.md"]), 0)

            archived = os.path.join(tmp, "sessions", "archive", "2026-07-04-1546.md")
            self.assertTrue(os.path.isfile(archived))
            with open(archived, "rb") as f:
                raw = f.read()
            self.assertFalse(raw.startswith(b"\xef\xbb\xbf"))
            text = raw.decode("utf-8")
            self.assertTrue(text.startswith("[consolidated 2026-07-04-1546]\n# Session 2026-07-04-1546"))
            self.assertIn("中文测试：无乱码", text)
            self.assertEqual(cmd_verify(tmp), 0)

    def test_verify_rejects_bom_and_mismatched_timestamp(self):
        with tempfile.TemporaryDirectory() as tmp:
            arch = os.path.join(tmp, "sessions", "archive")
            os.makedirs(arch, exist_ok=True)
            bad_ts = os.path.join(arch, "2026-07-04-1546.md")
            write_utf8_no_bom(bad_ts, "[consolidated 2026-07-04-9999]\n# Session\n")
            self.assertEqual(cmd_verify(tmp), 1)

            write_utf8_no_bom(bad_ts, "[consolidated 2026-07-04-1546]\n# Session\n")
            self.assertEqual(cmd_verify(tmp), 0)

            bom_file = os.path.join(tmp, "MEMORY.md")
            with open(bom_file, "wb") as f:
                f.write(b"\xef\xbb\xbf# BOM\n")
            self.assertEqual(cmd_verify(tmp), 1)


if __name__ == "__main__":
    unittest.main()
