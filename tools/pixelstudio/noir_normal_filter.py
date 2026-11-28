"""Smooth noisy inferred normals inside ink regions without crossing their edges.

Raw exact-source MoGe maps remain in the shared cache. This is a reproducible
rendering derivative, not a replacement normal estimate or silhouette fallback.
"""
import cv2
import numpy as np
from PIL import Image


def smooth_regions(normal, albedo, sigma=14.0, flatten=0.18):
    rgba = np.asarray(albedo.convert('RGBA'))
    vectors = np.asarray(normal.convert('RGB')).astype(np.float32)/127.5-1.0
    if vectors.shape[:2] != rgba.shape[:2]:
        raise ValueError('Albedo and source normals must have identical dimensions.')
    alpha = rgba[:, :, 3] > 32
    gray = cv2.cvtColor(rgba[:, :, :3], cv2.COLOR_RGB2GRAY)
    # Each connected flat-value region is a smoothing domain. Black ink lines
    # separate skin, coat, hair and hands, even where their gray values match.
    bands = np.digitize(gray, [48, 170])
    weights = cv2.GaussianBlur(alpha.astype(np.float32), (0,0), sigma)
    result = cv2.GaussianBlur(vectors*alpha[:, :, None], (0,0), sigma) / np.maximum(weights[:, :, None], 1e-6)
    for band in range(3):
        count, labels, stats, _ = cv2.connectedComponentsWithStats(((bands == band) & alpha).astype(np.uint8), 8)
        for index in range(1, count):
            x,y,w,h,area = stats[index]
            if area < 30: continue
            region = (labels[y:y+h, x:x+w] == index).astype(np.float32)
            local = vectors[y:y+h, x:x+w]
            weight = cv2.GaussianBlur(region, (0,0), sigma, borderType=cv2.BORDER_CONSTANT)
            summed = cv2.GaussianBlur(local*region[:, :, None], (0,0), sigma, borderType=cv2.BORDER_CONSTANT)
            smooth = summed / np.maximum(weight[:, :, None], 1e-6)
            average = local[region > 0].mean(axis=0)
            smooth = smooth*(1.0-flatten)+average*flatten
            result[y:y+h, x:x+w][region > 0] = smooth[region > 0]
    result /= np.maximum(np.linalg.norm(result, axis=2, keepdims=True), 1e-6)
    output = np.uint8(np.clip(np.rint((result+1.0)*127.5), 0, 255))
    return Image.fromarray(output)
