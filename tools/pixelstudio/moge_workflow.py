"""Shared ComfyUI workflow for OpenGL-space MoGe-2 normals."""

MODEL = "moge_2_vitl_normal_fp16.safetensors"


def graph(key, server_path):
    return {
        '1': {'class_type': 'LoadImage', 'inputs': {'image': server_path}},
        '2': {'class_type': 'LoadMoGeModel', 'inputs': {'model_name': MODEL}},
        '3': {'class_type': 'MoGeInference', 'inputs': {
            'moge_model': ['2', 0], 'image': ['1', 0], 'resolution_level': 9,
            'fov_x_degrees': 10.0, 'batch_size': 1, 'force_projection': True,
            'apply_mask': False, 'refine_steps': 0}},
        '4': {'class_type': 'MoGeRender', 'inputs': {'moge_geometry': ['3', 0], 'output': 'normal_opengl'}},
        '5': {'class_type': 'SaveImage', 'inputs': {
            'images': ['4', 0], 'filename_prefix': 'mad-villain-normals/'+key}},
    }
