import unittest
import numpy as np
from noir_motion_guides import frame

class MotionGuideTest(unittest.TestCase):
    def test_fixed_bone_lengths_during_hold_and_push(self):
        for study in ['hold-micro','palm-push']:
            for i in range(0,120,5):
                image,joints=frame(i/24,'southeast',study)
                self.assertEqual(image.size,(768,768))
                for side in ['near','far']:
                    arm=joints[side]
                    self.assertAlmostEqual(np.linalg.norm(np.array(arm['wrist'])-arm['elbow']),.98,places=6)
                    self.assertAlmostEqual(np.linalg.norm(np.array(arm['elbow'])-arm['shoulder']),np.hypot(.13,1.13),places=6)

    def test_locomotion_legs_retain_bone_lengths_in_all_authored_views(self):
        for direction in ['east','southeast','south','northeast','north']:
            for gait in ['walk','backpedal','strafe-left','strafe-right']:
                for time in [0,.2,.4,.6]:
                    _,joints=frame(time,direction,gait)
                    for side in ['near_leg','far_leg']:
                        hip,knee,ankle=map(np.array,joints[side])
                        self.assertAlmostEqual(np.linalg.norm(knee-hip),1.16,places=6)
                        self.assertAlmostEqual(np.linalg.norm(ankle-knee),1.16,places=6)

    def test_ready_hold_is_a_micro_motion(self):
        _,initial=frame(1.5,'southeast','hold-micro')
        for t in [2,2.5,3,3.5,4,4.5]:
            _,pose=frame(t,'southeast','hold-micro')
            self.assertEqual(pose['near']['shoulder'],initial['near']['shoulder'])
            self.assertLess(np.linalg.norm(np.array(pose['near']['wrist'])-initial['near']['wrist']),.15)

if __name__=='__main__':unittest.main()
