"""Safety checks for the new style pipeline, without requiring ComfyUI."""
import json
import hashlib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from PIL import Image
import noir_pipeline as pipeline


class PipelineTest(unittest.TestCase):
    def test_reference_changes_cannot_silently_replace_a_pack(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source = root / 'doctor.png'
            Image.new('RGBA', (768, 768), (255, 255, 255, 255)).save(source)
            with patch.object(pipeline, 'OUT', root / 'out'):
                pipeline.prepare('scientist', source)
                pack = root / 'out/scientist'
                rows = json.loads((pack / 'animation-queue-manifest.json').read_text())
                self.assertEqual(len(rows), 3)
                for row in rows:
                    self.assertEqual(row['fps'], 24)
                    self.assertNotIn('<Video 1>', row['prompt'])
                    self.assertIn('Empty hands', row['prompt'])
                with Image.open(pack / 'references/body.png') as body:
                    self.assertEqual(body.size, (768, 768))
                Image.new('RGBA', (768, 768), (120, 120, 120, 255)).save(source)
                with self.assertRaisesRegex(ValueError, 'Reference changed'):
                    pipeline.prepare('scientist', source)

    def test_unreviewed_roster_cannot_mass_queue(self):
        with self.assertRaisesRegex(ValueError, 'scientist style pilot'):
            pipeline.prepare('cop', Path('unused.png'))

    def test_review_binds_video_hash_and_delivery_frame_cadence(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            pipeline.write(root / 'animation-queue-manifest.json', [{'id': '901-noir-scientist-idle'}])
            source = root / 'source.mp4'; source.write_bytes(b'reviewed video')
            clip = {'id': '901-noir-scientist-idle', 'status': 'approved', 'source': str(source),
                    'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                    'selected_frames': [0, 2, 4], 'reason': 'Clean held idle, no firing or clipping.'}
            review = root / 'review.json'; pipeline.write(review, {'clips': [clip]})
            self.assertEqual(len(pipeline.reviewed_clips(root, review)), 1)
            clip['selected_frames'] = [0, 2, 7]
            pipeline.write(review, {'clips': [clip]})
            with self.assertRaisesRegex(ValueError, '12 fps'):
                pipeline.reviewed_clips(root, review)
            clip['selected_frames'] = [0, 2, 4]
            pipeline.write(review, {'clips': [clip]})
            source.write_bytes(b'new unreviewed replacement')
            with self.assertRaisesRegex(ValueError, 'source changed'):
                pipeline.reviewed_clips(root, review)


if __name__ == '__main__':
    unittest.main()
