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

#figure(
  image("images/overview.png"),

  caption: [Overview of process detailing what happens at each stage, more descriptive images available],
)

= Data Description

The data available are images. These images are in two formats. One is DICOM, the recommended format for medical images, and the other is in PNG. The images are chest X-rays.

The data can be categorized as TB-positive and normal. 

== Positive TB Images

These are chest x-ray images that have been taken and tested for TB already and the results were positive. These were sourced from the NIH portal and are in the format of DICOM. These have an ID in the format of UUID and are double nested.

When downloaded, the files are in zip format and upon extraction the file structure looks like this:

```text
650761c9-79fd-43e9-a50b-ffd4bcd14039                                              
└── 1.2.826.0.1.3680043.2.1125.1.1987707188258529255253844547861857               
    └── 1.2.826.0.1.3680043.2.1125.1.84803483488010727226141612467471751          
        └── 1.2.826.0.1.3680043.2.1125.1.50634073513295032690663563825745853.dcm  
```
Below is a description of each folder and file:
#grid(
  columns: (auto, 4fr),
  inset: 10pt,
  [*Patient ID (UUID)*:],
  [
    This is the folder at root. This is a patient ID that has been anonymized already.
  ],
  [*Study Instance UID*:],
  [
    This is the folder inside the patient_id folder. This is the key that is used directly in the NIH portal database.
  ],
  [*Series Instance UID*:],
  [
    This is the folder inside the study instance.These represent images that were grouped together under the same technical conditions during one study.
  ],
  [*Service Object Pair (SOP UID)*:],
  [
    This is the leaf of the hierarchy and it is the ID of the DICOM file.
  ],
)

The DICOM images are $652 times 689$.

=== Clinical Metadata

The images collected from NIH have metadata describing each patient. 6623 were used in the research. The metadata of the image were analyzed as follows 

==== Country Distribution

Country distribution is important to note as different countries use different X-ray machines.These machines are set to different exposure settings, and different processing guidelines. For instance, Belarus and South Africa have different protocols on how they use the X-ray machines, and it is best to look at this.

#figure(
  image("images/country_distribution_fixed.png", width: 80%),
  caption: [Country distribution of TB-positive samples],
)

Code snippet used:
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
Country         Percentage
Ukraine         33.93
Georgia         19.92
Kazakhstan      16.73
Belarus         13.76
Moldova          4.62
Romania          4.38
Kyrgyzstan       3.58
Azerbaijan       1.30
South Africa     0.85
Nigeria          0.66
India            0.26
Senegal          0.03
```

The images sampled lean more towards the European region than Africa. Ukraine, Georgia, and Kazakhstan are the top three represented countries.

==== Resistance Type

Another insight that can be pulled from the metadata is resistance type. Drug-resistant and drug-sensitive TB present different radiological patterns on the chest X-ray. Drug-resistant cases show more damage to the lungs while drug-sensitive cases show less.

In the positive sample we have 6 types of TB:

#grid(
  columns: (auto, 1fr),
  inset: 10pt,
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
  image("images/resistance_type_fixed.png", width: 75%),
  caption: [Resistance type distribution],
)

#table(
  columns: (auto, auto),
  [*type_of_resistance*], [*Representation (%)*],
  [MDR non XDR], [45.02],
  [Sensitive], [28.46],
  [XDR], [9.78],
  [Pre-XDR], [8.09],
  [Mono DR], [6.24],
  [Poly DR], [2.40],
)

==== CXR Outlier

In the metadata provided, some cases have chest X-rays that do not fit the usual patterns. These have been flagged as outliers by the NIH. These can also represent images that are on the extreme ends of the infection.

The images have been classed as:

- Normal
- Outlier
- Error

#figure(
  image("images/cxr_outlier_fixed.png", width: 65%),
  caption: [CXR quality flag distribution],
)

==== Case Definitions and Outcome

This shows the stage at which the disease is and what period the chest X-ray was taken. The case definitions include:

#grid(
  columns: (auto, 1fr),
  inset: 10pt,
  [*Relapse*:], [TB returned after being cured.],
  [*New*:], [First time the person has had TB.],
  [*Failure*:], [Previous TB treatment did not work.],
  [*Chronic TB*:], [Infection has progressed over months and years. In most cases, the lungs are severely damaged.],
)

#figure(
  image("images/case_definition_outcome_fixed.png", width: 90%),
  caption: [Case definition and outcome distributions],
)

==== Patient Duplication

In the data, we have patients with multiple images. It is best to see how they are spread so we do not end up with all X-ray images being from one patient, which would bias the model.

```python
print(f"Unique patients: {positive_sampled['patient_id'].nunique()} / {len(positive_sampled)} images")
print(positive_sampled['patient_id'].value_counts().describe())
```

Output:

```text
Unique patients: 5480 / 6623 images
count    5480.000000
mean        1.208577
std         0.717497
min         1.000000
25%         1.000000
50%         1.000000
75%         1.000000
max        16.000000
```

Upon deduplication, we resolved to 5480 images out of 6623. Most patients have a single image (mean 1.2, max 16). Looking how close the 70th and 50th percentile, we do not have alot of outliers other than the ones stated by the NIH team.
==== Image Masks
In preparation of this dataset and our experiment for lung segmentation, image masks were needed for our dataset to ask ground truth during training. This dataset did not have the masks. Multiple approach were reviewed to get the annotations and the best one was using the model by the NIH team built for segmentation.

This came about after trying out segmentation by hand and segmentation by model and reviewed the 10 results on which one captured the lung best. A secondary source(final year medical student) also confirmed that the model produced better segmentation compared to annotater.

==== Negative Images
This dataset was part of an integrated dataset consisting of 6810 images. Only the Darwin dataset was chosen from this integration that being 6106 images. This subset of the integrated dataset is called Darwin dataset. This is a pneumonia dataset has a range of images from $156 times 156$ to $5600 times 4700$ @Danilov2022.   
===== Images Masks
This included masks which were in PNG format and were later converted to `.niid.gz` format to match the file type the code was ready for.
This dataset also had annotations which were in json format. The annotations could be converted to `.niid.gz` and would be as effective as the png conversion

#pagebreak()

= Lung Segmentation Training
The goal of this pipeline is to produce lung segmentation model after training it on chest x-ray images.  
== Data
=== Aggregation of image files
This included an aggregation of images from IEE @cohen2020covid and  kaggle dataset @Kermany2018. These two datasets had annotations in the v7 labs dataset @v7labs. The annotations in the v7 labs repo have a file `original_filename` in its namespace and also in the json which was used in if figuring our the files to take what was the file for them. 
=== Getting masks
The masks available were in json but the lungcxr `lung-segmentation` pipeline expected the masks to be in `.niid.gz`. This is a Nift(Neuroimaging Informatics Technology Initiative) compressed format which allows a 3D masks for images. 

To convert the `json` annotations made by v7 labs using darwin annotate into a format it demanded for json to be imported and creating an image with all 0s symbolizing the background and as the json annotations are being read it substitutes those point with 1s. 

These are later saved as `.niid.gz`. In the `.niid.gz` we used the RAS(Right Anterior Superior) format for our positioning system.

Lastly, A mapping was to be created for the image against the mask. Using the annotations json to point to the original_filename of the file and the mask id. The output of this was a `all_files.csv` which includes all this mapping. 
==== Output
The output of this compilation produced two datasets; Nift_dataset/ and png_dataset. In the Nift_dataset/ we have `labels/` and `images`, these are in `.niid.gz` format. In png_dataset/ we had the same data in png formart. In the NIH repo, it was expected the images to be pngs and the masks to be `.niid.gz` hence the images from `png_dataset` were partnered up with masks from `Nift_dataset`. 

#figure(
  image(
    //TODO: work on this pipeline overview
    "images/lungsegfixed.png"
  ),
  caption: "Lung segmentation pipeline as done in the cluster "
)
For segmentation we use the NIH lung CXR segmentation repository. The pipeline features 5 processes:

1. Data preparation
2. Training
3. Validation
4. Evaluation
5. Inference

== Data Preparation

This stage has `data_prep` and `generate_input_files`. 
For data prepping, it means the code reads the covid annotation json filse and then finds the expected path for the png file from the dataset made and its matching Nift_dataset label. Files which had either the image or the mask missing were skipped. 16 images were skipped in our case and we had about 6504.  

It also involves Mask scaling. This is done by reading each image binary with SimpleITK. The PNG binary has values from 0 to 255 and the values are compared to produce 0 and 1. Every value that is 255 is 1 and everything else is 0.

```python
def scale_reference_mask(file):
    img = sitk.ReadImage(file) == 255
    sitk.WriteImage(img, str(pathlib.Path(file).parent / pathlib.Path(file).name))
```

If an image does not have a lung region then it is dismissed. About 108 images were skipped in our case leaving about 6380.
The output of this initial prepping was a `covid_manifest.csv` which contained these images and their mapping to `.niid.gz`.

The second half of data preparation involved generating input files from our dataset. The goal is to create `val_input.csv`, `train_inputs.csv` and `test_inputs.csv`. The process and creation of these involves getting the `covid_manifest.csv` and shuffling the pairs. After that it creats the inputs files 5 times changing the order each time hence you have 5 folds of the input files. Upon random selection on the 5 collection, I chose one and these were to be the inputs for training.

Input files are generated for training, validation, and testing. All images with their matching masks are shuffled, then split:

- 75.02% training(4786 images)
- 12.49% validation(797 images)
- 12.49% testing(797 images)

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

The output of this training were two models; cxr_weight_loss.pt and cxr_weight_lastepoch.pt. The cxr_weight_loss was the model where the validation generalized the best compared to the last epoch. This is the one that gets overwritten after each run. The cxr_weight_lastepoch model is the one which was produced at the end of the training loop. It is saved once

== Validation

After each epoch, the model is validated by running it with the images in `val_inputs.csv` and comparing the validation loss. If the loss is minimal, that epoch's weights are selected hence building the `cxr_weight_loss` weights. The training involved 100 epochs with 4 batch size and a learning rate of 0.001. The validation set included about (797 images). During training the epoch with the smallest error loss was selected. The best was epoch 86 it had a val loss of 0.1323. 

== Inference

In this stage the model is tested on unseen data. The code involves reading using SimpleITK and converting the RGB image to grayscale as it makes it easier to make binary masks from grayscale images. Resampling happens in here for images so that the image fits the models expected input size after this the actual inference is run in the `_predict_prob_model_input_size`. 
After predicting, a mask in `.nrrd` (near raw raster data) format is saved and written to the `pred_seg_file` column in the CSV. The outputs were used to during evaluation of the model. 
== Evaluation
For evaluation the dataset needed to be refined even more to fit the code. The code expected `.nrrd` as ground truth but our ground truth were in `.niid.gz` hence the masks used for evaluation were converted to `.nrrd`. Therefore in the results folder we have `covid_test` which is the segmentations made inference the model(797 images). This is from the collection `test_inputs.csv`. The `covid_ref_fixed` contains are our converted `.nrrd` ground truth of the `test_inputs.csv` folder.
The evaluation process computes overlap and surface distance measures from the predicted binary masks. The outputs of our evaluation are the `overlap_results.csv` and `surface_distance_results.csv`

These techniques of evaluation were inspired my the SimpleITK team @segmentation-eval. 
=== Surface Distance analysis
==== Hausdorff distance
Hausdorff distance is the maximum distance between any point on the first set and its nearest point on the second set, and vice versa @hausdorff-distance. In our case we will be measuring the worst case boundary error between the predicted and the reference.
This metric measures boundary alignment.
```txt
count 	797.000000
mean 	71.994069 	
std 	58.369681 	
min 	13.000000 	
25% 	39.217343 	
50% 	57.584720 	
75% 	84.214013 	
max 	678.488025 	
```
This result shows we have large outlier data in this model. These are cases where the prediction was very off looking at the min and the max of the statistics. The distribution of this dataset is right skewed as the median is less than the mean. Looking at the standard deviation it also means that some boundaries are way off whilst others are more precise.
==== Mean Surface Distance
This is also known as the Mean distance to agreement is a metric that measures the average distance between the boundary points of two shapes or volumetric segment @mean-distance. It tells how far the predicted mask is edge is from the reference edge on average.

```txt
mean_surface_distance 	
mean 		10.326127 	
std 		7.660720 	
min 		2.610469 
25% 		6.440266
50% 		8.438700
75% 		11.719070
max 	 	95.538869
```
The mean is very low, 10 mm is an admirable amount. We do also have outliers which have a surface distance of 95mm which is too big of a gap.

Other units like median surface, standard deviation surface and max distance surface were calculated but due to their fluctuating and spurious values they were not used. 

=== Overlap measures
==== Jaccard
This is a measurement of how similar two sets of items are. This also known as the jaccard index or jaccard similarity .In our case we are using the jaccard similarity to compare how similar our predicted mask matches against the reference mask which is our ground truth. The sets are generated by first converting our masks into binary masks of 1 and 0.
Then using SimpleITK each pixel is compared.
Below is the analysis of our jaccard similarity over 797 images of the covid dataset.
```txt
count 	797.000000 
mean 	0.904791 
std 	0.050317 
min 	0.558498 
25% 	0.888669 
50% 	0.918583 
75% 	0.935847 
max 	0.970691 
```
This is good training as it shows we have a 90% union in our mean  and the standard deviation being 0.05 which shows our model is consistent. Our median is also higher than mean making the distribution left score. 
==== Dice
Similary to jaccard, dice also measures how similar the ground truth is to the predicted segmentation. The formula for dice score is $ "DSC" = frac(2 |P inter R|, |P| + |R|) $. Where *P* means predicted and *R* means referenced. When the value of jaccard increases so does the dice score  
Below is the analysis of the results 

```txt
count  	797.000000 
mean 	 0.949229 	
std 	 0.029884 	
min 	 0.716713 	
25% 	 0.941053 	
50% 	 0.957564 	
75% 	 0.966861 	
max 	 0.985128 	

```
==== Volume similarity
This does not focues on overlap as such but mostly pixel count of the predicted and reference mask. The metric answers whether or not the models predictions are producing large masks or not. In our case it is mostly looking at the foreground and not the background.    
```txt
count 	797.000000 
mean 	 	-0.007084 
std 	 	0.069497 	
min 	 	-0.402028 
25% 	 	-0.039264 
50% 	 	-0.011142 
75% 	 	0.017255 	
max 	 	0.508830 	
```
With our mean being `-0.007` it shows that our model is unbiased in size. We do have an outlier hence our max is around 0.5
==== Confusion matrix
False negative is used in a confusion matrix where a truth is classified as false. The concept transfers here for lung segmentation. In our case it means that a model will mark pixel as background whilst the pixel is actually foreground(lung). 
False positive is our case means the model classified an pixel that is foreground as lung.

```txt
false_negative 	false_positive
mean 	 	0.053264 	0.025812
std 		0.036718 	0.035663
min 		0.007116 	0.001128
25% 	0.029707 	0.009516
50% 	0.044958 	0.016016
75% 	0.066487 	0.026999
max 	0.363840 	0.457849
```
This helps us figure out whether or not our model is hallucinating or not. Our mean has a 2:1 ratio on the false positive and false_negative scale. Meaning is twice as likely to hallucinate a false background than a lung.



= Lung CXR Evaluation
After creation of the model from the `covid dataset` an inference was run on another dataset. This was the `TB-positive` dataset from NIH and also Darwin dataset from v7 labs @Danilov2022.
== TB-Positive pipeline
This pipeline used 6623 images from NIH. Filtering out the data based on criteria was not done because most of the factors like country and outlier are not strong factors to that can alter the experiment.
=== Running inference
The `--post_process` was set to true meaning that in cases where segmentation created some small extractions which were not part of the main segment they should be smoothed out. Outside this change the inference was run on the similar parameters as done in the covid inference. 
=== Running evaluation
Considering we have the masks for our ground truth for TB, running an evaluation meant evaluating the outputs of inference in terms of surface distance which looks at the Hausdorff distance between the predicted mask and the ground truth mask. 

During evaluation also looks at the overlap between the mask predicted and ground truth mask.
==== Outputs
===== Surface Distance analysis
= Lung CXR Cluster Pipeline
#figure(
  image("images/lungseginference.png"),
  caption: "running inference of segmentation on cluster"
)
On the cluster, inference was run on the TB-positive images and also on the negative PNG images.

== Inputs

Since we are simply inferencing, the TB-positive images consisted of an image path and ID, and so did the normal images. The CSV for TB-positive had 6623 entries but only 3500 were selected for segmentation (random selection). For normal we already had 3500 images. Both sets have an ID and file path to the image.

The inference simply runs by following the file path and running segmentation of the files with the weights from NIH.

Considering that the TB images are in DICOM and have a resolution that differs from the standard ($512 times 512$), they are resampled into $512 times 512$ when running inference. The sliding window (the box used to scan over an image) is also set to $512 times 512$. Post-processing is set to true so that during segmentation, tiny segments are ignored.

== Internal Process

When running inference, no error is calculated because there is no single source of ground truth. Error is calculated during training. During training, Dice and focal loss are used. The Dice component measures overlap between the ground truth mask and predicted mask.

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
#figure(
  image(
    "images/classificationw_outseg.png"
  )
)
In this stage we look at the image as it is without any removal or extraction of parts. It involves looking at the whole image and the window focuses on the whole image.

=== Data

The data for this stage are the images, both normal and TB-positive ones. The normal images are in PNG format but the TB-positive images are in DICOM, which meant there was a need to convert so that both images are in the same binary format. Both datasets are in grayscale already.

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

During this process we produce the `val_inputs.csv`, `test_input.csv`, and `train_inputs.csv`, but first we remove the outlier-flagged images in the TB datasets, as these affect the model's generalization.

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

#figure(
  image(
    "images/classificationw_seg.png"
  )
)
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

This "blacks out" the background of the image and only keeps the lungs. The result is saved an image

=== Training

During training we simply run the same `train.py` as was used in classification without segmentation but the twist is that we point to the `classification_data_segmented` folder where only have masked images. The output is `train_classifier_segmented.pt`. The weights are saved in results.

=== Inferencing

During inference with the segmented model, the confidence ranged from 0.9 to 1.0 for TB positives. We ran the inference with the same number of images as the non-segmented classifier. We only had 3 non-100% confident images.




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

// Link your file (e.g., works.bib or works.yml)
#bibliography("ref.bib")
