import importlib.util
import json
import tempfile
import time
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('valtz_bridge_server', PROJECT / 'agent_bridge/server.py')
server = importlib.util.module_from_spec(spec)
spec.loader.exec_module(server)


class ValtzStatusTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='comfyqueuebar-valtz-')
        self.root = Path(self.temp.name)
        self.bridge = server.Bridge(self.root)

    def tearDown(self):
        self.temp.cleanup()

    def test_missing_snapshot_is_not_available(self):
        result = self.bridge.call('valtz_status', {}, None)
        self.assertFalse(result['available'])
        self.assertEqual(result['jobs'], [])

    def test_fresh_and_stale_snapshot(self):
        job = {'id': 'j1', 'title': '07a', 'source': 'cli', 'status': 'running', 'stage': 'denoise', 'percent': 40}
        payload = {'enabled': True, 'checked_at': time.time(), 'jobs': [job, {**job, 'id': 'j0', 'status': 'completed'}], 'errors': []}
        (self.root / 'valtz.json').write_text(json.dumps(payload))
        result = self.bridge.call('valtz_status', {}, None)
        self.assertTrue(result['available'])
        self.assertFalse(result['stale'])
        self.assertEqual([item['id'] for item in result['running']], ['j1'])
        payload['checked_at'] = time.time() - 60
        (self.root / 'valtz.json').write_text(json.dumps(payload))
        result = self.bridge.call('valtz_status', {}, None)
        self.assertTrue(result['stale'])
        self.assertFalse(result['available'])

    def test_rejects_arguments(self):
        with self.assertRaises(ValueError):
            self.bridge.call('valtz_status', {'unexpected': 1}, None)


if __name__ == '__main__':
    unittest.main()
