import torchxrayvision as xrv
import torchvision
import torch
import skimage.io
import numpy as np

# Load image
img = skimage.io.imread("~/my_lung_data/labels/original/person100_bacteria_477.jpeg")
img = xrv.datasets.normalize(img, 255)  # scale to [-1024, 1024] range xrv expects
if img.ndim == 3:
    img = img.mean(2)  # convert to grayscale if RGB
img = img[None, ...]  # add channel dim

transform = torchvision.transforms.Compose([
    xrv.datasets.XRayCenterCrop(),
    xrv.datasets.XRayResizer(512)
])
img = transform(img)
img = torch.from_numpy(img).unsqueeze(0)  # add batch dim

seg_model = xrv.baseline_models.chestx_det.PSPNet()
seg_model.eval()

with torch.no_grad():
    output = seg_model(img)

# output shape: [1, 14, 512, 512] — channel order matches seg_model.targets
targets = seg_model.targets
left_lung_idx = targets.index("Left Lung")
right_lung_idx = targets.index("Right Lung")

left_lung_mask = torch.sigmoid(output[0, left_lung_idx]) > 0.5
right_lung_mask = torch.sigmoid(output[0, right_lung_idx]) > 0.5

combined_lung_mask = (left_lung_mask | right_lung_mask).numpy().astype(np.uint8) * 255
skimage.io.imsave("lung_mask.png", combined_lung_mask)
print("Saved lung_mask.png")
