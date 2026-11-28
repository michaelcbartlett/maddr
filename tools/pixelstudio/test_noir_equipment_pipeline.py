import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import noir_equipment_pipeline as pipeline


class EquipmentPipelineTests(unittest.TestCase):
    def test_audit_covers_catalog_without_claiming_legacy_readiness(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(pipeline, 'PACK', Path(directory)):
            data = pipeline.audit()
            source = pipeline.read(pipeline.ROOT / 'godot/data/items.json')
            self.assertEqual({row['id'] for row in data['legacy_items']}, {row['id'] for row in source})
            self.assertTrue(all(not row['shop_ready'] for row in data['legacy_items']))
            self.assertEqual(len(data['installed_prototype_modules']), 3)
            self.assertEqual(len(data['views']), 8)

    def test_routing_keeps_weapon_and_body_work_separate(self):
        self.assertEqual(pipeline.routes({'look': 'Fins line the barrel'}), ['ink_weapon_geometry'])
        self.assertEqual(pipeline.routes({'look': 'Giant magnet on your backpack'}), ['illustrated_scientist_layer'])
        self.assertEqual(pipeline.routes({'look': 'Scope on gun and shoulder'}), ['illustrated_scientist_layer', 'ink_weapon_geometry'])

    def test_prepare_and_queue_bind_current_scientist_and_default_to_dry_run(self):
        import queue_h3_animations as queue
        with tempfile.TemporaryDirectory() as directory, patch.object(pipeline, 'PACK', Path(directory)):
            pipeline.prepare(['magnet'], ['southeast'])
            pipeline.validate_references()
            with patch.object(queue, 'main', return_value=0) as enqueue:
                self.assertEqual(pipeline.main(['queue']), 0)
                options = enqueue.call_args.args[0]
                self.assertNotIn('--submit', options)
                self.assertEqual(options[options.index('--limit') + 1], '1')
            manifest = pipeline.read(Path(directory) / 'animation-queue-manifest.json')
            manifest[0]['scientist_body_sha256'] = 'stale'
            pipeline.write(Path(directory) / 'animation-queue-manifest.json', manifest)
            with self.assertRaisesRegex(ValueError, 'Scientist reference changed'):
                pipeline.validate_references()

    def test_prepare_rejects_unknown_or_weapon_only_items(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(pipeline, 'PACK', Path(directory)):
            with self.assertRaisesRegex(ValueError, 'Unknown equipment'):
                pipeline.prepare(['unknown'], ['east'])
            with self.assertRaisesRegex(ValueError, 'weapon geometry'):
                pipeline.prepare(['fins'], ['east'])


if __name__ == '__main__':
    unittest.main()
