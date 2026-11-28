import math
import unittest
import numpy as np
from build_noir_motion_orbits import frame,NAMES


class OrbitGuideTest(unittest.TestCase):
    def test_constant_bones_and_held_cycle_windows(self):
        for study in ['walk','run','walk-fire']:
            lengths={}
            for i in range(240):
                image,row=frame(i/24,study)
                self.assertEqual(row['station'],NAMES[min(7,i//30)])
                self.assertEqual(row['held'],i%30<24)
                for name in ['near','far']:
                    leg=np.array(row['joints'][name+'_leg'])
                    self.assertAlmostEqual(np.linalg.norm(leg[1]-leg[0]),1.16,places=6)
                    self.assertAlmostEqual(np.linalg.norm(leg[2]-leg[1]),1.16,places=6)
                    arm=row['joints'][name]
                    for a,b in [('shoulder','elbow'),('elbow','wrist')]:
                        value=np.linalg.norm(np.array(arm[a])-np.array(arm[b]));key=name+a+b
                        if key not in lengths:lengths[key]=value
                        self.assertAlmostEqual(value,lengths[key],places=6)
                rgb=np.asarray(image)
                non_background=np.any(rgb!=np.array([20,32,43]),axis=2)
                self.assertFalse(non_background[:4].any() or non_background[-4:].any())
                self.assertFalse(non_background[:,:4].any() or non_background[:,-4:].any())


if __name__=='__main__':unittest.main()
