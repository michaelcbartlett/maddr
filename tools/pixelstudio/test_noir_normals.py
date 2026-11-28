import unittest
import numpy as np
from PIL import Image
from noir_normal_filter import smooth_regions

class NormalFilterTest(unittest.TestCase):
    def test_smooths_noise_and_preserves_separate_ink_regions(self):
        random=np.random.default_rng(42)
        albedo=np.full((80,80,4),255,np.uint8)
        albedo[:,39:41,:3]=0
        vectors=np.zeros((80,80,3),np.float32);vectors[:]=(0,0,1)
        vectors[:,:39,0]=0.45;vectors[:,41:,0]=-0.45
        vectors+=random.normal(0,0.09,vectors.shape)
        vectors/=np.linalg.norm(vectors,axis=-1,keepdims=True)
        raw=Image.fromarray(np.uint8((vectors+1)*127.5))
        result=np.asarray(smooth_regions(raw,Image.fromarray(albedo),sigma=7)).astype(float)/127.5-1
        self.assertLess(result[10:70,10:30,0].std(),vectors[10:70,10:30,0].std()*0.3)
        self.assertGreater(result[20:60,34:38,0].mean(),0.25)
        self.assertLess(result[20:60,42:46,0].mean(),-0.25)
        self.assertTrue(np.allclose(np.linalg.norm(result,axis=-1),1,atol=.015))

if __name__=='__main__':unittest.main()
