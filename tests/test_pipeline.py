import importlib.util
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / f'{name}.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class TimestampTests(unittest.TestCase):
    def test_both_transcribers_format_the_same_way(self):
        for name in ('transcribe', 'transcribe_full'):
            stamp = load(name).stamp
            self.assertEqual(stamp(0), '00:00:00.000')
            self.assertEqual(stamp(3661.5), '01:01:01.500')
            self.assertEqual(stamp(59.9996, srt=True), '00:01:00,000')
            self.assertEqual(stamp(-2), '00:00:00.000')


class PipelineArgumentTests(unittest.TestCase):
    def run_pipeline(self, *args):
        return subprocess.run([sys.executable, str(ROOT / 'pipeline.py'), *args],
                              capture_output=True, text=True)

    def test_rejects_missing_arguments(self):
        result = self.run_pipeline('only-one-argument')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Expected audio', result.stderr)

    def test_rejects_unknown_mode(self):
        with tempfile.TemporaryDirectory() as directory:
            result = self.run_pipeline('lecture.m4a', directory, '--fast')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Unknown mode', result.stderr)


class TranscriberArgumentTests(unittest.TestCase):
    def test_missing_audio_fails_before_loading_models(self):
        with tempfile.TemporaryDirectory() as directory:
            result = subprocess.run([sys.executable, str(ROOT / 'transcribe.py'),
                                     str(Path(directory) / 'missing.m4a'), '--output-dir', directory],
                                    capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn('Audio file does not exist', result.stderr)


if __name__ == '__main__':
    unittest.main()
