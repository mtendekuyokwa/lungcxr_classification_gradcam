#set page(margin: (x: 2.5cm, y: 2.5cm))
#set text(font: "Libertinus Serif", size: 11pt)
#set par(leading: 0.65em)
#set heading(numbering: "1.1")

#align(center)[
  #block(text(size: 22pt, weight: "bold")[
    Lung CXR Classification with Grad-CAM
  ])

  #block(text(size: 14pt)[
    To What Extent Does Segmentation Affect Classification?
  ])

  #v(1em)
  #block(text(size: 10pt, style: "italic")[
    Replication report — NIH TB Chest X-ray dataset + Kaggle Normal Chest X-ray dataset
  ])
]

#v(2em)

#table(
  columns: (auto, auto),
  stroke: none,
  [*Dataset*:], [NIH TB CXR + Kaggle Normal CXR],
  [*Segmentation model*:], [ResNet-UNet (NIH lung_cxr_segmentation)],
  [*Classification model*:], [ResNet18 (ImageNet-initialized)],
  [*Explainability*:], [Grad-CAM],
  [*Research question*:], [Does lung segmentation improve TB classification accuracy?],
)

#pagebreak()

#outline()

#pagebreak()

= Data Description

The data available are images in two formats. One is DICOM, the recommended format for medical images, while the other is in PNG. The images are chest X-rays.

== Positive Images

These were sourced from the NIH portal and are in the format of DICOM. These have an ID in the format of UUID and are double nested.

When downloaded, the files are in zip format and upon extraction the file structure looks like this:

```text
650761c9-79fd-43e9-a50b-ffd4bcd14039                                              ← Patient ID (UUID)
└── 1.2.826.0.1.3680043.2.1125.1.1987707188258529255253844547861857               ← Study Instance UID
    └── 1.2.826.0.1.3680043.2.1125.1.84803483488010727226141612467471751          ← Series Instance UID
        └── 1.2.826.0.1.3680043.2.1125.1.50634073513295032690663563825745853.dcm  ← SOP Instance UID (the actual file)
```

#grid(
  columns: (auto, 1fr),
  [*Patient ID (UUID)*:],
  [
    This is a patient ID that has been anonymized already.
  ],
  [*Study Instance UID*:],
  [
    This is the key that is used directly in the NIH portal.
  ],
  [*Series Instance UID*:],
  [
    These represent images that were grouped together under the same technical conditions during one study.
  ],
  [*Service Object Pair (SOP UID)*:],
  [
    This is the leaf of the hierarchy and it is the ID of the DICOM file.
  ],
)

The DICOM images are $652 times 689$.

== Clinical Metadata

The images collected from NIH have metadata describing each patient. Out of the 6623 total images, 3500 were used for the positive class. The selected images were selected randomly from the set.

Metadata columns with missing values:

#table(
  columns: (auto, auto),
  [*Column*], [*Missing Count*],
  [comorbidity], [1473],
  [number_of_children], [1363],
  [number_of_daily_contacts], [932],
  [bmi], [657],
  [series_uid], [0],
  [pred_seg_file], [0],
  [patient_id], [0],
  [study_uid], [0],
  [cxr_file], [0],
  [sex], [0],
  [age_of_onset], [0],
  [condition_id], [0],
  [dicom_path], [0],
  [education], [0],
  [case_definition], [0],
  [diagnosis_code], [0],
  [employment], [0],
  [type_of_resistance], [0],
  [country], [0],
  [outcome], [0],
  [imagingstudy_id], [0],
  [imaging_date], [0],
  [series_instance_content_url], [0],
  [series_modality_cd], [0],
  [cxr_outlier], [0],
)

We have 26 columns in the metadata. Four columns have significant missingness: comorbidity (1473), number_of_children (1363), number_of_daily_contacts (932), and bmi (657). The remaining 22 columns are fully populated.

=== Country Distribution

Country distribution is important to note as different countries use different X-ray machines, different exposure settings, and different processing pipelines. For instance, Belarus and South Africa have different protocols on how they use the X-ray machines, and it is best to look at this.

#figure(
  image("images/country_distribution.png", width: 80%),
  caption: [Country distribution of TB-positive samples],
)

```python
country_counts = positive_sampled['country'].value_counts()
country_counts.plot(kind='barh', figsize=(8,5), title='Country distribution')
plt.xlabel('Number of images')
plt.tight_layout()
plt.show()

print((country_counts / len(positive_sampled) * 100).round(2))
```

Output:

```text
country
Ukraine         33.97
Georgia         20.60
Kazakhstan      16.00
Belarus         13.60
Moldova          4.57
Romania          4.43
Kyrgyzstan       3.89
Azerbaijan       1.20
South Africa     0.83
Nigeria          0.60
India            0.26
Senegal          0.06
```

The images sampled lean more towards the European region than Africa. Ukraine (33.97%), Georgia (20.60%), and Kazakhstan (16.00%) are the top three represented countries.

=== Resistance Type

Drug-resistant and drug-sensitive TB present different radiological patterns on the chest X-ray. Drug-resistant cases show more damage to the lungs while drug-sensitive cases show less.

In the positive sample we have 6 types of TB:

#grid(
  columns: (auto, 1fr),
  [*MDR non XDR*:],
  [
    Multidrug resistant but not extensively drug resistant. This means the TB cannot be cured by the first line of medicines like isoniazid and rifampicin.
  ],
  [*Sensitive*:],
  [
    This can be cured with the first line of medicine.
  ],
  [*XDR*:],
  [
    Extensively drug resistant. The TB does not respond to the most standard medicines.
  ],
  [*Pre-XDR*:],
  [
    Pre-extensively drug resistant TB. Resistant to both rifampicin and fluoroquinolone.
  ],
  [*Mono DR*:],
  [
    Mono drug resistant tuberculosis. Resistant to the first line of medication.
  ],
  [*Poly DR*:],
  [
    Poly drug resistant tuberculosis. Resistant to two or more standard drugs but not both isoniazid and rifampicin.
  ],
)

#figure(
  image("images/resistance_type.png", width: 75%),
  caption: [Resistance type distribution],
)

```python
resistance_counts = positive_sampled['type_of_resistance'].value_counts()
print(resistance_counts)
print((resistance_counts / len(positive_sampled) * 100).round(2))

resistance_counts.plot(kind='bar', figsize=(7,4), title='Resistance type distribution')
plt.ylabel('Count')
plt.xticks(rotation=45, ha='right')
plt.tight_layout()
plt.show()
```

Output:

```text
type_of_resistance
MDR non XDR    1560
Sensitive      1020
XDR             338
Pre-XDR         284
Mono DR         218
Poly DR          80

type_of_resistance
MDR non XDR    44.57
Sensitive      29.14
XDR             9.66
Pre-XDR         8.11
Mono DR         6.23
Poly DR         2.29
```

#table(
  columns: (auto, auto),
  [*type_of_resistance*], [*Representation (%)*],
  [MDR non XDR], [44.57],
  [Sensitive], [29.14],
  [XDR], [9.66],
  [Pre-XDR], [8.11],
  [Mono DR], [6.23],
  [Poly DR], [2.29],
)

=== CXR Outlier

In the metadata provided, some cases have chest X-rays that do not fit the usual patterns. These have been flagged as outliers. These can also represent images that are on the extreme ends of the infection.

The images have been classed as:

- Normal
- Outlier
- Error

#figure(
  image("images/cxr_outlier.png", width: 65%),
  caption: [CXR quality flag distribution],
)

```python
outlier_counts = positive_sampled['cxr_outlier'].value_counts()
print(outlier_counts)
print((outlier_counts / len(positive_sampled) * 100).round(2))

outlier_counts.plot(kind='bar', figsize=(6,4), title='CXR quality flag distribution')
plt.ylabel('Count')
plt.tight_layout()
plt.show()
```

Output:

```text
cxr_outlier
normal     2724
outlier     769
error         7

cxr_outlier
normal     77.83
outlier    21.97
error       0.20
```

=== Case Definitions and Outcome

This shows the stage at which the disease is and what period the chest X-ray was taken. The case definitions include:

#grid(
  columns: (auto, 1fr),
  [*Relapse*:], [TB returned after being cured.],
  [*New*:], [First time the person has had TB.],
  [*Failure*:], [Previous TB treatment did not work.],
  [*Chronic TB*:], [Infection has progressed over months and years. In most cases, the lungs are severely damaged.],
)

#figure(
  image("images/case_definition_outcome.png", width: 90%),
  caption: [Case definition and outcome distributions],
)

```python
fig, axes = plt.subplots(1, 2, figsize=(12,4))
positive_sampled['case_definition'].value_counts().plot(
    kind='bar', ax=axes[0], title='Case definition'
)
positive_sampled['outcome'].value_counts().plot(
    kind='bar', ax=axes[1], title='Outcome'
)
plt.tight_layout()
plt.show()
```

=== Patient Duplication

In the data, we have patients with multiple images. It is best to see how they are spread so we do not end up with all X-ray images being from one patient, which would bias the model.

```python
print(f"Unique patients: {positive_sampled['patient_id'].nunique()} / {len(positive_sampled)} images")
print(positive_sampled['patient_id'].value_counts().describe())
```

Output:

```text
Unique patients: 3129 / 3500 images
count    3129.000000
mean        1.118568
std         0.442691
min         1.000000
25%         1.000000
50%         1.000000
75%         1.000000
max         6.000000
```

Upon deduplication, we resolved to 3129 images out of 3500. Most patients have a single image (mean 1.12, max 6).

== Negative Images

These use the dataset from Kaggle referenced by Tawsifur Rahman. This dataset includes 3500 images which have been curated from the pneumonia dataset. The data is in PNG format at $512 times 512$ resolution.

Out of the 3500 images:

- 406 CXR images are collected from the National Library of Medicine (NLM)
- 3094 from the Radiological Society of North America (RSNA)

This includes data from the Montgomery County chest X-ray set and the Shenzhen chest X-ray set.

The metadata is minimal (simply the image size), so not much insight can be drawn from it. A check for duplicates found none.

```python
print(f"Number of duplicate rows in negative_sampled: {negative_sampled.duplicated().sum()}")
```

Output:

```text
Number of duplicate rows in negative_sampled: 0
```

The data was also reviewed to see if it was augmented using a shell script:

```bash
ls -l ./Normal/ | awk '{print $5}' | sort | uniq -c | sort -nr | head -n 20
```

This showed that some images were augmented because PNGs are lossless images when rotated.

#pagebreak()

= Lung Segmentation

For segmentation we use the NIH lung CXR segmentation repository. The pipeline features 5 processes:

1. Data preparation
2. Training
3. Validation
4. Evaluation
5. Inference

== Data Preparation

In this stage two activities are done. Firstly, the images are paired with their masks.

This is done by reading each image binary with SimpleITK. The PNG binary has values from 0 to 255 and the values are compared to produce 0 and 1. Every value that is 255 is 1 and everything else is 0.

```python
def scale_reference_mask(file):
    img = sitk.ReadImage(file) == 255
    sitk.WriteImage(img, str(pathlib.Path(file).parent / pathlib.Path(file).name))
```

The images and corresponding binary masks are then collected:

```python
def _get_all_files(
    input_json_dir, input_cxr_dir, input_reference_mask_dir, output_csv_filename
):
    all_json_files = glob.glob(str(pathlib.Path(input_json_dir) / "*.json"))
    cxr_files = []
    seg_files = []
    for file in all_json_files:
        with open(file) as f:
            data = json.load(f)
            cxr_file = str(pathlib.Path(input_cxr_dir) / data["image"]["filename"])
            seg_file = str(
                pathlib.Path(input_reference_mask_dir)
                / (data["image"]["url"].split("/")[5] + ".png")
            )
            scale_reference_mask(seg_file)
            cxr_files.append(cxr_file)
            seg_files.append(seg_file)

    return cxr_files, seg_files
```

The JSON file contains metadata pointing to the mask ID. It is a mapping of the X-ray and segmentation mask. The mask is a pixel-level map where lung pixels are 1 and everything else is 0.

Input files are generated for training, validation, and testing. All images with their matching masks are shuffled, then split:

- 75.5% training
- 12.5% validation
- 12.5% testing

== Training

This uses a model called ResNet-UNet to view images and draw the outline of the lungs. It learns by comparing the reference mask repeatedly. The model was trained on a COVID dataset containing about 12,000 images. The annotation was done using the Darwin annotator.

During training, the mask and the X-ray stay aligned using MONAI.

```python
val_transforms = Compose(
    [
        LoadImaged(keys=["img", "seg"]),
        EnsureChannelFirstd(keys=["img", "seg"]),
        Resized(
            keys=["img", "seg"], spatial_size=img_size, mode=("bilinear", "nearest")
        ),
        RepeatChanneld(keys=["img", "seg"], repeats=3),
        ScaleIntensityd(keys=["img", "seg"]),
        NormalizeIntensityd(
            keys=["img"],
            subtrahend=[0.485, 0.456, 0.406],
            divisor=[0.229, 0.224, 0.225],
            channel_wise=True,
        ),
    ]
)
```

The images are resized to $256 times 256$ to make the batching better.

The process loops through the epochs. It takes in the images and produces a predicted lung map. Then the reference mask is compared using DiceFocalLoss as a score of how wrong it is. Using backpropagation these internal weights are adjusted to reduce the error.

== Validation

After each epoch, the model is validated by running it with the images and comparing the validation loss. If the loss is minimal, that epoch's weights are selected.

```python
if (epoch + 1) % val_interval == 0:
    model.eval()
```

== Evaluation

The evaluation process computes various overlap and surface distance measures from the predicted binary masks by the segmentation model.

#table(
  columns: (auto, auto, auto, auto, auto, auto),
  [*Condition*], [*Dice*], [*IoU*], [*Hausdorff*], [*Mean Surf. Dist.*], [*Median Surf. Dist.*],
  [No augmentation], [0.9445], [0.9002], [62.9599], [9.2118], [0.0],
  [With augmentation], [0.9395], [0.8949], [60.8487], [1.8332], [0.0],
)

The Dice score of 0.9445 (without augmentation) and 0.9395 (with augmentation) indicate strong segmentation performance. The mean surface distance improved significantly with augmentation (9.21 to 1.83).

The NIH segmentation model predicts a binary mask covering *both lungs as a single region*. It does not distinguish left from right lung, nor does it detect individual lesions or cavities within the lung. The mask is a coarse anatomical segmentation — any pixel belonging to either lung is set to 1, and everything outside (chest wall, mediastinum, bones, diaphragm, background) is set to 0. This is a whole-lung detection task, not a fine-grained lesion segmentation.

== Inference

In this stage the model is tested on unseen data. The code involves reading using SimpleITK and converting the RGB image to grayscale. Prediction happens in the MONAI pipeline where the image is resized to the specified image size.

After predicting, a mask in `.nrrd` (near raw raster data) format is saved and written to the `pred_seg_file` column in the CSV.

== Model

On the cluster the repo was cloned and the weights were pulled. Using git-lfs, the weights were available in 3 formats:

1. `cxr_lung_segment_excluding_heart_224.pt` — segmentation mask that excludes the cardiac silhouette, trained at 224 $times$ 224
2. `cxr_lung_segment_including_heart_224.pt` — segmentation mask that includes the heart region, trained at 224 $times$ 224
3. `cxr_lung_segment_including_heart_512.pt` — same mask definition, trained at 512 $times$ 512

The difference between including vs. excluding the heart is significant: when the heart is included in the mask, the classifier sees cardiac tissue alongside the lungs, which introduces anatomical noise that is irrelevant to TB detection. However, the *excluding heart* variant was only available at 224 resolution, which is too low for the downstream classifier (which operates at 512 $times$ 512). Upscaling a 224-resolution mask to 512 would introduce interpolation artifacts at the lung boundaries.

The trial was run with `cxr_lung_segment_including_heart_512.pt` because it was the recommended variant at the native 512 resolution, avoiding the resolution mismatch. A 512 $times$ 512 *excluding heart* weight was not available in the released model set.

#pagebreak()

= Lung CXR Cluster Pipeline

On the cluster, inference was run on the TB-positive images and also on the negative PNG images.

== Inputs

Since we are simply inferencing, the TB-positive images consisted of an image path and ID, and so did the normal images. The CSV for TB-positive had 6623 entries but only 3500 were selected for segmentation (random selection). For normal we already had 3500 images. Both sets have an ID and file path to the image.

The inference simply runs by following the file path and running segmentation of the files with the weights from NIH.

Considering that the TB images are in DICOM and have a resolution that differs from the standard ($512 times 512$), they are resampled into $512 times 512$ when running inference. The sliding window (the box used to scan over an image) is also set to $512 times 512$. Post-processing is set to true so that during segmentation, tiny segments are ignored.

== Internal Process

When running inference, no error is calculated because there is no single source of ground truth — error is calculated during training. During training, Dice and focal loss are used. The Dice component measures overlap between the ground truth mask and predicted mask.

The training involves looking for overlap in masking points made by humans and the masking points predicted by the model.

The Dice component is mixed with focal loss where the pixels in the lung interior have the same weight as those at the edges.

== Output

The output of segmentation is a `.nrrd` (near raw raster data) file. The goal is not to classify the segmentation but to simply produce it. No external metadata is in the `.nrrd`. The mask is later taken and used in classification. The masking covers the whole lung, not a specific part or lesion.

#pagebreak()

= Classification

Classification is done in two forms:

1. Images that are *#emph[not segmented]* are classified
2. Images that *#emph[are segmented]* are classified

This builds two models. The goal is to see how much segmentation affects the accuracy of the model's inference.

== Classification Without Segmentation

In this stage we look at the image as it is without any removal or extraction of parts. It involves looking at the whole image and the window focuses on the whole image.

=== Data

The data for this stage are the images — both normal and TB-positive ones. The normal images are in PNG format but the TB-positive images are in DICOM, which meant there was a need to convert so that both images are in the same binary format. Both datasets are in grayscale already.

During this process, to avoid the model being skewed toward one end, only 3500 images were converted and used for training. Hence, in total only 7000 images were involved in the training.

Below is the DICOM-to-PNG conversion script:

```python
tb_df = pd.read_csv('tb_positive_files.csv')
tb_sample = tb_df.sample(n=3500, random_state=42)
tb_dest = pathlib.Path('classification_data/Tuberculosis')
tb_dest.mkdir(parents=True, exist_ok=True)

converted, failed, skipped = 0, 0, 0
for i, f in enumerate(tb_sample['cxr_file']):
    src = pathlib.Path(f)
    dst = tb_dest / f"{i:05d}.png"
    if dst.exists():
        skipped += 1
        continue
    try:
        ds = pydicom.dcmread(src)
        arr = ds.pixel_array.astype(np.float32)
        arr = arr - arr.min()
        if arr.max() > 0:
            arr = arr / arr.max()
        arr = (arr * 255).astype(np.uint8)
        img = Image.fromarray(arr).convert('RGB')
        img.save(dst)
        converted += 1
    except Exception as e:
        print(f"Failed: {src} — {e}")
        failed += 1

print(f"Converted {converted} TB images, {failed} failed, {skipped} already done")
```

=== Data Preparation

During this process we produce the `val_inputs.csv`, `test_input.csv`, and `train_inputs.csv`. First we remove the outlier-flagged images in the TB datasets, as these affect the model's generalization.

```python
# Filter out outlier/error flagged images
tb = tb[tb['cxr_outlier'] == 'normal'].copy()
print(f"TB pool after outlier filtering: {len(tb)}")
tb['label'] = 1
tb['class'] = 'Tuberculosis'
```

We then load the CSV for normal images and split into train, val, and test:

```python
normal_shuffled = normal.sample(frac=1, random_state=42).reset_index(drop=True)
n_norm = len(normal_shuffled)
normal_train = normal_shuffled.iloc[:int(n_norm*0.70)]
normal_val   = normal_shuffled.iloc[int(n_norm*0.70):int(n_norm*0.85)]
normal_test  = normal_shuffled.iloc[int(n_norm*0.85):]
```

We do the same for the TB-positive images:

```python
tb_train = tb[tb['patient_id'].isin(tb_train_p)]
tb_val   = tb[tb['patient_id'].isin(tb_val_p)]
tb_test  = tb[tb['patient_id'].isin(tb_test_p)]

# Balance TB train set down to a fixed sample size
TB_TRAIN_TARGET = 3500
if len(tb_train) > TB_TRAIN_TARGET:
    tb_train = tb_train.sample(n=TB_TRAIN_TARGET, random_state=42)
```

We then combine these into collective CSV files containing both positive and negative images:

```python
cols = ['cxr_file', 'label', 'class', 'patient_id']

train_df = pd.concat([tb_train[cols], normal_train[cols]], ignore_index=True).sample(
    frac=1, random_state=42
)
val_df   = pd.concat([tb_val[cols], normal_val[cols]], ignore_index=True).sample(
    frac=1, random_state=42
)
test_df  = pd.concat([tb_test[cols], normal_test[cols]], ignore_index=True).sample(
    frac=1, random_state=42
)

train_df.to_csv('train.csv', index=False)
val_df.to_csv('val.csv', index=False)
test_df.to_csv('test.csv', index=False)
```

Resulting split:

#table(
  columns: (auto, auto, auto),
  [*Split*], [*TB*], [*Normal*],
  [Train], [2461], [2450],
  [Validation], [532], [525],
  [Test], [507], [525],
)

=== Training

In this stage we build a binary classifier for tuberculosis (TB vs. normal). The model used is ResNet18 and the goal is to output two classes: TB-positive or normal. In the training loop, we get the batch, learn, and adjust the weights. When the validation error is at its lowest, the weights are saved.

In the process of building the model, we load ResNet18 with ImageNet pretrained weights. It runs for 100 epochs. The output was the `train_classifier.pt` and it was found at iteration 42 with a validation loss of 0.0006.

For training we use cross-entropy loss, comparing logits and targets. The validation loss is calculated using averaged cross-entropy while accuracy is simply measured using the predicted labels against the true labels. Validation loss determines whether or not to save the weights.

=== Inference

Once the model is built we run and test it on `test_input.csv`. When running the `tb_classifier.pt` with confidence level 1 being TB-positive and 0 being Normal, the range was 0.583 to 1. 90% of the confidence was between 0.98 and 1. In summary, we had 8 non-100% confident results out of 100 images.

=== Output

The output is a CSV with the following columns:

#table(
  columns: (auto, auto, auto),
  [*Output*], [*Meaning*], [*States*],
  [true_label], [Actual value], [Tuberculosis / Normal],
  [predicted], [Predicted value], [Tuberculosis / Normal],
  [confidence], [Floating number between 0 and 1], [],
)

== Classification With Segmentation

Classification with segmentation uses the same approach as without segmentation, but with the images masked to show only the lungs.

=== Data Preparation (Masking Images)

The most important step is masking: we take the images and apply the segmentation mask so that the model only sees the lungs during training.

Firstly the image is loaded and the mask is loaded too. The mask is in `.nrrd` format where the binary has 1 as lung and 0 as background.

```python
mask_sitk = sitk.ReadImage(str(seg_path))
mask_arr = sitk.GetArrayFromImage(mask_sitk).squeeze()
```

After this, the image and the mask are aligned on top of each other:

```python
if mask_arr.shape != img_arr.shape:
    mask_img = Image.fromarray((mask_arr > 0).astype(np.uint8) * 255).resize(
        (img_arr.shape[1], img_arr.shape[0]), Image.NEAREST
    )
    mask_arr = np.array(mask_img) > 0
else:
    mask_arr = mask_arr > 0
```

The code resizes if there is a mismatch between the image and mask. If there is no mismatch, the image is simply applied.

```python
masked = img_arr.copy()
masked[~mask_arr] = 0
```

This "blacks out" the background of the image and only keeps the lungs. The result is saved as images.

=== Training

During training we simply run the same `train.py` as was used in classification without segmentation. The output is `train_classifier_segmented.pt`. The weights are saved in results.

=== Inferencing

During inference with the segmented model, the confidence ranged from 0.9 to 1.0 for TB positives. We ran the inference with the same number of images as the non-segmented classifier. We only had 3 non-100% confident images.

=== Alternative Combination Methods

The pipeline above uses the simplest combination: binary masking (black out background, keep lungs). Several alternatives exist and were not explored in this replication:

- *Confidence-weighted masking*: instead of a hard 0/1 mask, use the raw segmentation logits (continuous values between 0 and 1) as an alpha channel. This preserves soft boundaries and allows the classifier to learn how much to trust the mask edges.
- *Multi-channel input*: feed the masked image as one channel and the raw image as a second channel, letting the classifier learn which regions matter.
- *Segmentation as attention*: use the predicted mask as a spatial attention map inside the classifier network (via element-wise multiplication of feature maps), rather than pre-processing the input.
- *Joint training*: train segmentation and classification together in a multi-task architecture, sharing the encoder backbone. The segmentation decoder guides the classifier's attention during training via a combined loss.

These methods were out of scope but represent natural next steps for quantifying how much segmentation *can* improve classification when the two tasks are tightly coupled.

=== Grading Segmentation Quality for Subset Routing

The segmentation model produces a Dice score only during evaluation (when ground-truth masks exist). During inference on unlabeled data, no ground-truth mask is available, so the true segmentation quality is unknown. However, several proxies can be used to estimate it:

- *Mask size / lung area*: a mask that covers an implausibly small or large fraction of the image likely indicates a failure. For example, normal lungs typically occupy 15–30% of a CXR. Masks outside this range can be flagged.
- *Mask connectivity*: a valid lung mask should consist of 1–2 large connected components (left and right lung). Fragmented masks with many small islands suggest poor segmentation.
- *Boundary smoothness*: irregular or implausibly jagged boundaries, measured by the contour perimeter-to-area ratio, can indicate failure.

Using these heuristics, images could be graded into quality tiers:

#table(
  columns: (auto, auto, auto),
  [*Grade*], [*Criteria*], [*Action*],
  [Excellent], [Mask area 15–30%, 1–2 components, smooth boundary], [Pass to classifier with high weight],
  [Good], [Mask slightly outside range or minor fragmentation], [Pass to classifier with moderate weight],
  [Poor], [Mask clearly wrong (tiny area, many fragments)], [Fall back to unsegmented classifier],
)

This tiered routing was not implemented in this replication but offers a way to avoid degrading classification when segmentation fails — a risk that the current binary masking approach does not address.

#pagebreak()

= Grad-CAM

Grad-CAM is added to show the raw model attention, as we can only use confidence for that. The class activation map has colors which convey different messages on the heatmap.

#table(
  columns: (auto, auto),
  [*Color*], [*Activation Intensity*],
  [Blue], [Low],
  [Cyan], [Medium-Low],
  [Green], [Medium],
  [Yellow], [Medium-High],
  [Orange], [High],
  [Red], [Very High],
)

Grad-CAM does not affect the confidence level of the model's output.

We ran `predict_gradcam.py` on 100 images — the same ones used in the earlier inference step.

In `predict_gradcam.py`, the image is loaded and then run with the `tb_classifier.pt` weights, producing:

- Probability
- Predicted class (Normal or Tuberculosis)
- Confidence (between 0 and 1)

The `with torch.no_grad()` context manager prevents memory from being saved. After the forward pass, a backward run happens where the last layer is reviewed. The script calculates the derivative gradient and tweaks it to see how much the network's output changes.

The Grad-CAM produces an attention map that is upscaled to $512 times 512$. The attention map is then passed through a color map — higher values turn bright red (high activation) and lower values turn blue (low activation). The overlay is then constructed and merged with the input image.

== Inference — No Segmentation

During this stage, unseen TB-positive images are run and produce results. Here is an example of a non-segmented image predicted as TB-positive (correct):

#figure(
  image("images/gradcam_no_seg.png", width: 100%),
  caption: [
    Grad-CAM overlay on non-segmented image predicted as TB-positive.
    Active regions are around the chest and not specifically around the lung.
  ],
)

The Grad-CAM heatmap shows the model attending to the chest area broadly rather than the lung region specifically.

== Inference — With Segmentation

The image is first taken and segmented before being sent to the Grad-CAM inference process.

#figure(
  image("images/gradcam_seg.png", width: 100%),
  caption: [
    Grad-CAM overlay on segmented image. The activation map aligns more closely with the lung region.
  ],
)

= Comparison

#table(
  columns: (auto, auto, auto),
  [*Metric*], [*Without Segmentation*], [*With Segmentation*],
  [Confidence range], [0.583 – 1.0], [0.9 – 1.0],
  [Non-100% confident (per 100)], [8], [3],
  [Grad-CAM focus], [Chest area (diffuse)], [Lung region (focused)],
)

== Conclusion

Segmented images showed more focused Grad-CAM attention on the lung region compared to non-segmented images, and the model achieved higher confidence scores. Segmentation helps the classifier focus on the relevant anatomy, leading to more confident predictions.
