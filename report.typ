#set page(numbering: "I",margin: (x: 2.5cm, y: 2.5cm))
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
  image("images/overview_fixed.png"),

  caption: [Overview of process detailing what happens at each stage, more descriptive images available],
)

= Data Description

The data available are images. These images are in two formats. One is DICOM, the recommended format for medical images, and the other is in PNG. The images are chest X-rays.

The data can be categorized as TB-positive and normal. 

== Positive TB Images

These are chest X-ray images that were taken and tested for TB with positive results. They were sourced from the NIH portal and are in DICOM format. Each image has a UUID-based ID and is double-nested.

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
    This is the folder inside the study instance. These represent images that were grouped under the same technical conditions during one study.
  ],
  [*Service Object Pair (SOP UID)*:],
  [
    This is the leaf of the hierarchy and it is the ID of the DICOM file.
  ],
)

The DICOM images are $652 times 689$.

=== Clinical Metadata

The images collected from NIH have metadata describing each patient. 6623 images were used in the research. The metadata of the images was analyzed as follows: 

==== Country Distribution

Country distribution is important to note as different countries use different X-ray machines. These machines are set to different exposure settings and processing guidelines. For instance, Belarus and South Africa have different protocols on how they use the X-ray machines, and it is best to look at this.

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

Upon deduplication, we resolved to 5480 images out of 6623. Most patients have a single image (mean 1.2, max 16). Looking at how close the 75th and 50th percentiles are, we do not have many outliers other than those flagged by the NIH team.
==== Image Masks
In preparation for this dataset and our lung segmentation experiment, image masks were needed as ground truth during training. This dataset did not have the masks. Multiple approaches were reviewed for obtaining annotations, and the best one was using the NIH team's segmentation model.

This was decided after trying both manual and model-based segmentation and reviewing the 10 results to see which captured the lung best. A secondary source (a final-year medical student) also confirmed that the model produced better segmentation than the annotator.

==== Negative Images
This dataset was part of an integrated set of 6810 images. Only the Darwin dataset was chosen from this integration, consisting of 6106 images. This subset is called the Darwin dataset. It is a pneumonia dataset with images ranging from $156 times 156$ to $5600 times 4700$ @Danilov2022.   
===== Image Masks
This subset included masks in JSON format that were later converted to `.niid.gz` to match the file type the code expected.
The dataset also had annotations in JSON format. The annotations could be converted to `.niid.gz` and would be as effective as the PNG conversion. The first conversion was simple but did not produce binary output; since our code expects binary masks, they were converted into binary form.

#pagebreak()

= Lung Segmentation Training
The goal of this pipeline is to produce lung segmentation model after training it on chest x-ray images.  
== Data
=== Aggregation of image files
This included an aggregation of images from IEE @cohen2020covid and  kaggle dataset @Kermany2018. These two datasets had annotations in the v7 labs dataset @v7labs. The annotations in the v7 labs repo contain an `original_filename` field in their JSON, which was used to determine which files to include. 
=== Getting masks
The masks available were in json but the lungcxr `lung-segmentation` pipeline expected the masks to be in `.niid.gz`. This is a Nift(Neuroimaging Informatics Technology Initiative) compressed format which allows a 3D masks for images. 

To convert the JSON annotations made by v7 labs using Darwin Annotate into the required format, the JSON was imported and an image of all zeros (background) was created. As the JSON annotations were read, those points were substituted with 1s. 

These are later saved as `.niid.gz`. In the `.niid.gz` we used the RAS (Right Anterior Superior) format for our positioning system.

Lastly, a mapping was created between each image and its mask, using the annotations JSON to link the `original_filename` to the mask ID. The output was an `all_files.csv` containing all these mappings. 
==== Output
The output of this compilation produced two datasets: `Nift_dataset/` and `png_dataset/`. In the `Nift_dataset/` we have `labels/` and `images/` in `.niid.gz` format. In `png_dataset/` we had the same data in PNG format. The NIH repo expected the images to be PNGs and the masks to be `.niid.gz`, so the images from `png_dataset/` were paired with masks from `Nift_dataset/`. 

#figure(
  image(
    //TODO: work on this pipeline overview
    "images/covid-pipeline.png"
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
For data preparation, the code reads the COVID annotation JSON files and then finds the expected path for the PNG file from the dataset and its matching Nift_dataset label. Files that had either the image or the mask missing were skipped. 16 images were skipped in our case, leaving about 6504.  

It also involves mask scaling. This is done by reading each image's binary data with SimpleITK. The PNG binary has pixel values from 0 to 255, which are compared to produce 0 and 1. Every value equal to 255 becomes 1, and everything else becomes 0.

```python
def scale_reference_mask(file):
    img = sitk.ReadImage(file) == 255
    sitk.WriteImage(img, str(pathlib.Path(file).parent / pathlib.Path(file).name))
```

If an image does not have a lung region, then it is skipped. About 108 images were skipped in our case, leaving about 6380.
The output of this initial prep was a `covid_manifest.csv` containing these images and their mapping to `.niid.gz`.

The second half of data preparation involved generating input files from our dataset. The goal is to create `val_input.csv`, `train_inputs.csv`, and `test_inputs.csv`. The process of creating these involves getting the `covid_manifest.csv` and shuffling the pairs. After that it creates the input files 5 times, changing the order each time, hence you have 5 folds of input files. Upon random selection from the 5 collections, I chose one, and these became the inputs for training.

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

The output of this training were two models: cxr_weight_loss.pt and cxr_weight_lastepoch.pt. The cxr_weight_loss was the model whose validation generalized the best, compared to the last epoch. This model gets overwritten after each run. The cxr_weight_lastepoch model is the one produced at the end of the training loop and is saved once.

== Validation

After each epoch, the model is validated by running it with the images in `val_inputs.csv` and comparing the validation loss. If the loss is minimal, that epoch's weights are selected hence building the `cxr_weight_loss` weights. The training involved 100 epochs with a batch size of 4 and a learning rate of 0.001. The validation set included about 797 images. During training, the epoch with the smallest error loss was selected. The best was epoch 86, which had a validation loss of 0.1323. 

== Inference

In this stage the model is tested on unseen data. The code reads using SimpleITK and converts the RGB image to grayscale, as it makes it easier to produce binary masks from grayscale images. Resampling happens here so that the image fits the model's expected input size. After this, the actual inference is run in `_predict_prob_model_input_size`. 
After predicting, a mask in `.nrrd` (near raw raster data) format is saved and written to the `pred_seg_file` column in the CSV. The outputs were used during evaluation of the model. 
== Evaluation
For evaluation the dataset needed to be refined even more to fit the code. The code expected `.nrrd` as ground truth but our ground truth were in `.niid.gz` hence the masks used for evaluation were converted to `.nrrd`. Therefore in the results folder we have `covid_test`, which contains the segmentations made during model inference (797 images from `test_inputs.csv`). The `covid_ref_fixed` contains our converted `.nrrd` ground truth from the `test_inputs.csv` folder.
The evaluation process computes overlap and surface distance measures from the predicted binary masks. The outputs of our evaluation are the `overlap_results.csv` and `surface_distance_results.csv`

These evaluation techniques were inspired by the SimpleITK team @segmentation-eval. 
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
This result shows we have large outliers in this model. These are cases where the prediction was very off, looking at the min and max of the statistics. The distribution of this dataset is right-skewed, as the median is less than the mean. Looking at the standard deviation, it also means that some boundaries are way off while others are more precise.
==== Mean Surface Distance
This is also known as the Mean distance to agreement. It is a metric that measures the average distance between the boundary points of two shapes or volumetric segments @mean-distance. It tells how far the predicted mask's edge is from the reference edge on average.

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
The mean is very low — 10 px is an admirable amount. We also have outliers with a surface distance of 95 px, which is too large a gap.

Other units like median surface, standard deviation surface and max distance surface were calculated but due to their fluctuating and spurious values they were not used. 

=== Overlap measures
==== Jaccard
This is a measurement of how similar two sets of items are. This also known as the jaccard index or jaccard similarity .In our case we are using the jaccard similarity to compare how similar our predicted mask matches against the reference mask which is our ground truth. The sets are generated by first converting our masks into binary masks of 1 and 0.
Then, using SimpleITK, each pixel is compared.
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
This is good training as it shows we have a 90% union in our mean, and the standard deviation being 0.05 shows our model is consistent. Our median is also higher than the mean, making the distribution left-skewed. 
==== Dice
Similarly to Jaccard, Dice also measures how similar the ground truth is to the predicted segmentation. The formula for Dice score is $ "DSC" = frac(2 |P inter R|, |P| + |R|) $. Where *P* means predicted and *R* means referenced. When the value of Jaccard increases, so does the Dice score.  
Below is the analysis of the results: 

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
This does not focus on overlap as such, but mostly on pixel count of the predicted and reference mask. The metric answers whether or not the model's predictions are producing large masks or not. In our case it is mostly looking at the foreground and not the background.    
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
With our mean being `-0.007`, it shows that our model is unbiased in size. We do have an outlier, hence our max is around 0.5.
==== Confusion matrix
False negative is used in a confusion matrix where a true case is classified as false. The concept transfers here for lung segmentation. In our case it means that a model will mark a pixel as background whilst the pixel is actually foreground (lung). 
False positive in our case means the model classified a pixel that is actually background as lung.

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
This helps us figure out whether or not our model is hallucinating. Our mean has a 2:1 ratio on the false positive and false negative scale, meaning the model is twice as likely to hallucinate a false background than a lung.



= Lung CXR Evaluation
After creation of the model from the `covid dataset` an inference was run on another dataset. This was the `TB-positive` dataset from NIH and also Darwin dataset from v7 labs @Danilov2022.
== TB-Positive review 
This pipeline used *6623* images from NIH. Filtering the data based on criteria was not done because most factors like country and outlier flag are not strong enough to alter the experiment.
=== Running inference
The `--post_process` was set to true, meaning that in cases where segmentation created some small disconnected segments that were not part of the main region, they should be smoothed out. Outside this change, the inference was run with the same parameters as the COVID inference. 
=== Running evaluation
Considering we have the masks for our ground truth for TB, running an evaluation meant evaluating the outputs of inference in terms of surface distance, which looks at the Hausdorff distance between the predicted mask and the ground truth mask. 
During evaluation, the process also looks at the overlap between the predicted mask and the ground truth mask.

==== Outputs
===== Surface Distance analysis
#table(
  columns:(auto,auto,auto),
  [],[hausdorff_distance  ],[mean_surface_distance],
[mean], [ 239.603401],[  36.065442],
[std ],[ 269.903290],[  58.973325],
[min ],[   3.000000],[   0.327875],
[25% ],[  61.611687],[   7.490517],
[50% ],[ 145.065502],[  17.220925],
[75% ],[ 332.372532],[  44.504697],
[max ],[2959.547432],[1792.278045],
)
         
The results of our inference tell multiple stories about how well segmentation was done on each image. 
Firstly looking at the `mean_surface_distance`, it shows that our mean is 36 and our max value is 1792. This means that we have outliers that are very large. We can categorize these outliers as *bad*. This is confirmed by the standard deviation being 58. It also shows that the model leans towards the lower values. We also have a mean of *239* in our `hausdorff_distance` which tells a similar story. It shows the model is not performing well as our outlier max is about 2959.55 which is very far from the mean.

The median of mean_surface_distance shows that it is 17.22, which is lower, and compared to the 75th percentile, our inference has more *bad* classifications compared to *good* and *excellent*.

===== Overlap surface analysis
Below is analysis of the overlap between the overlap of the ground truth mask and the predicted mask;
#table(
  columns:(auto,auto,auto,auto,auto,auto),
  [],[jaccard],[dice],[volume_similarity],[false_negative],[false_positive],
[mean] , [  0.876266 ] ,[  0.925779 ]       ,[  0.080102 ] ,   [  0.035801 ],    [  0.078278 ],
[std]  , [ 0.142391  ] ,[ 0.110951  ]       ,[ 0.192320  ] ,   [ 0.068934  ],    [ 0.086257  ],
[min]  , [ 0.000000  ] ,[ 0.000000  ]       ,[-1.989272  ] ,   [ 0.000000  ],    [ 0.000133  ],
[25%]  , [ 0.857475  ] ,[ 0.923270  ]       ,[-0.000812  ] ,   [ 0.011871  ],    [ 0.016486  ],
[50%]  , [ 0.924066  ] ,[ 0.960535  ]       ,[ 0.022668  ] ,   [ 0.019760  ],    [ 0.044350  ],
[75%]  , [ 0.958847  ] ,[ 0.978991  ]       ,[ 0.093368  ] ,   [ 0.035568  ],    [ 0.110088  ],
[max]  , [ 0.985908  ] ,[ 0.992904  ]       ,[ 1.982999  ] ,   [ 1.000000  ],    [ 0.593964  ],
)
Here we are mostly looking at how much of the mask of the predicted model matches the mask of the reference. The most important columns in the table
are the dice coefficient and the confusion matrix values i.e false_positive & false_negative. 

The mean is 0.925, which means that most of the image masks match the reference. The standard deviation being far from the mean shows that we have many outliers. 
== Negative cases evaluation
==== Surface distance analysis
Below is the surface distance analysis for normal cases;
#table(
columns:(auto, auto, auto, auto, auto, auto ) ,
  [],[Hausdorff_distance  ],[mean_surface_distance],
[mean ],[  39.170230],           [   4.756922],
[std  ],[  27.462107],           [   2.871496],
[min  ],[   6.324555],           [   1.181732],
[25%  ],[  21.213203],           [   3.007164],
[50%  ],[  30.364453],           [   3.940433],
[75%  ],[  48.259714],           [   5.491318],
[max  ],[ 231.603109],           [  50.250552],
)
Considering that both our standard deviation and mean are lower in `hausdorff_distance` and `mean_surface_distance`, it shows that our model is skewed to the left, but we do have outliers.
===== Overlap surface analysis
Below is analysis of the overlap between the overlap of the ground truth mask and the predicted mask;
#table(
  columns: (auto, auto, auto, auto,auto, auto),
[],           [jaccard],         [dice],  [volume_similarity],  [false_negative],  [false_positive],
[mean ], [   0.896642], [   0.944661],          [0.002240],       [0.053475],       [0.028132],
[std  ], [   0.051913], [   0.030882],          [0.071569],       [0.035448],       [0.027846],
[min  ], [   0.448730], [   0.619480],         [-0.627719],       [0.005683],       [0.000144],
[25%  ], [   0.879146], [   0.935687],         [-0.032350],       [0.030361],       [0.012244],
[50%  ], [   0.910308], [   0.953049],         [-0.003568],       [0.045272],       [0.019462],
[75%  ], [   0.930681], [   0.964096],          [0.027536],       [0.065959],       [0.032782],
[max  ], [   0.972978], [   0.986304],          [0.642086],       [0.528503],       [0.324164],
)
The Dice result shows that the mean is 0.9, meaning that we have high accuracy in terms of our predicted masks against our reference masks. Looking at the 25th, 50th, and 75th percentiles, this is confirmed.  

==  Categorization metric for segmentation
Based on the data analysis, grouping the image inference into *excellent*, *good*, and *bad* is important but not simple. Using only one metric could tell half the story, so it is best to choose a collection of sensible rules. 

For categorization we will use not only Dice but also Hausdorff distance. The problem of using Dice alone is that it looks at whole overlap and does not reveal local errors. Hausdorff fills in this gap by showing how far off the model is. For instance, if we have two cases where both have a Dice score of 0.9 but one has a Hausdorff of 40 px and another 500 px, this shows that about 500 px of the second prediction is wrong, which can affect classification.
The third parameter was the `mean_surface_distance`. The goal of this parameter is to work in collaboration with the `hausdorff_distance`, as `hausdorff_distance` only shows one part of the review. Hausdorff distance catches the localization failures while `mean_surface_distance` catches overall mismatch.
Below are the threshold calculations used:
*Excellent*
$ "Excellent" <=> "Dice" >= 0.93 and "Hausdorff" <= 50 and "MSD" <= 8 $
The Dice being greater than 0.93 was chosen because the average Dice score for normal was 0.94 and even the 25th percentile had 0.93 as the Dice score. The Hausdorff distance being set to 50 is good because 50 is a tolerable amount considering the Dice being 0.93. 

*Bad*

$ "Bad" <=> "Dice" < 0.80 or "Hausdorff" > 200 or "MSD" > 25 $
A bad masking means Dice is very low, the overlap does not match well, and the Hausdorff distance is very high and even the mean is above 25.

*Good*

$ "Good" <=> not("Excellent") and not("Bad") $

All images that are not excellent or bad are flagged as good. That means they have a Dice in the range of 0.80–0.93, a Hausdorff distance of 50–200, and a mean surface distance of 8–25.

#pagebreak()
= Classification
#figure(
  image(
    "images/classification_classes.png"
  )
)
The goal of this is to train a model that classifies a masked chest x-ray image into TB positive or Normal. The pipeline will involve splitting the inputs with equal representation in each class to prevent biases, running epochs whilst using cross-entropy-loss as a validation technique to update the weights and finally running inference and evaluation. 
=== Data
For preparation of this pipeline the images were converted to PNGs. Considering that we needed representative representation of excellent, good, and bad, only a total of 6000 images were used. 
=== Data Preparation
==== Splitting
After this process, we produce the `val_inputs.csv`, `test_input.csv`, and `train_inputs.csv`. These are produced after reshuffling the `all_inputs.csv`. They each have 4 columns: `dice_score` for the Dice coefficient, `hausdorff_distance` for the Hausdorff distance, `has_tb` for whether it is a TB image, `pred_mask` for the predicted mask, and `image_path`. Augmentation was done on the "bad" masked images as they had lower representation overall.
Below is a summary of the split ensuring representation

```txt
Train: 4198 | Val: 897 | Test: 905

Train (n=4198):
quality  bad  excellent  good   All
has_tb                             
0         43       1482   574  2099
1        944        381   774  2099
All      987       1863  1348  4198

Val (n=897):
quality  bad  excellent  good  All
has_tb                            
0          9        317   123  449
1        202         81   165  448
All      211        398   288  897

Test (n=905):
quality  bad  excellent  good  All
has_tb                            
0         10        319   123  452
1        203         83   167  453
All      213        402   290  905
```

As this split shows, there are some cases where there are more images of one class compared to the other. This was left as is in terms of the classes, as it showed the actual representation of our dataset and extra augmentation would have caused overfitting.  

The most important step is masking: we take the images and apply the segmentation mask so that the model only sees the lungs during training.
===== Masking images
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

In this stage, we build a binary classifier for tuberculosis (TB vs. normal). The model used is ResNet18 @resnet18 and the goal is to output two classes: TB-positive or normal. In the training loop, we get the batch, learn, and adjust the weights. When the validation error is at its lowest, the weights are saved.

In the process of building the model, we load ResNet18 with ImageNet pretrained weights. It runs for 56 epochs. The output was the `train_classifier.pt` and it was found at iteration two with a validation loss of 0.9989.

For training we use cross-entropy loss, comparing logits and targets. The validation loss is calculated using averaged cross-entropy while accuracy is simply measured using the predicted labels against the true labels. Validation loss determines whether or not to save the weights.

=== Inference

Once the model is built we run and test it on `test_input.csv`. When running the `tb_classifier.pt` with confidence level 1 being TB-positive and 0 being Normal. Upon running the inference, a `prediction.csv`  was produced with `tb_probability` being the most important column. It showed cases where the model is overconfident and cases where it was simply precise. 

=== Evaluation
We first need to review our accuracy, precision, recall, and F1 score. After running the inference, below are the results:

$ "Accuracy" = ("TP" + "TN") / ("TP" + "TN" + "FP" + "FN") = (444 + 452) / 905 = 896 / 905 = 0.9901 $

$ "Recall" = "TP" / ("TP" + "FN") = 444 / (444 + 9) = 444 / 453 = 0.9801 $

$ F_1 = 2 times ("Precision" times "Recall") / ("Precision" + "Recall") = 2 times (1.0 times 0.9801) / (1.0 + 0.9801) = 0.9900 $

Here is a summary of the inference
#table(
  columns: (auto,auto),
  [*Metric*], [*value*],

[Accuracy            ],[99.01% ],
[Precision           ], [100.00%],
[Recall (Sensitivity)], [98.01%], 
[F1 Score            ], [99.00%] ,
)
Below is the confusion matrix of the model

#table(
  columns:(auto,auto,auto), 
  [],[Predicted Normal],[Predicted TB],
  [Normal],[452],[0],
  [TB],[9],[444]
)

Review of each category/quality
#figure(
  image("results/per_quality_breakdown.png"),
)

#table(
  columns: (auto, auto, auto),
  [*Category*], [*Correct*], [*Wrong*],
  [Normal], [452], [0],
  [TB], [444], [9],
  [Excellent], [394], [8],
  [Good], [290], [0],
  [Bad], [212], [1],
)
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

The `with torch.no_grad()` context manager prevents memory from being saved. After the forward pass, a backward run happens where the last layer is reviewed. The script calculates the derivative gradient and tweaks it to see how much the network's output changes.

The Grad-CAM produces an attention map that is upscaled to $512 times 512$. The attention map is then passed through a color map — higher values turn bright red (high activation) and lower values turn blue (low activation). The overlay is then constructed and merged with the input image.

Upon review of the collection of model on a collection of image, the heat map focused more on the left lobe compared to the right lung.  
Below are comparison of four images of excellent,good and bad
#grid(
  columns: (auto,auto),
  gutter: 2em,
figure(
    image("images/gradcam-badseg-tb-positive.png",width: 78%),
    caption: [Grad-CAM for *bad* segmentation *TB* positive]
  ),

figure(
    image("images/gradcam-excellent-segmentation-tbpositive.png",width: 78%),
    caption: [Grad-CAM for *excellent* segmentation *TB* positive]
  ),

figure(
    image("images/gradcam-normal-badseg.png",width: 78%),
    caption: [Grad-CAM for *bad* segmentation - *Normal*]
  ),

figure(
    image("images/grad-cam-normal-excellent.png",width: 78%),
    caption: [Grad-CAM for *excellent* segmentation - *Normal*]
  ),
  figure(
    image(
      "images/gradcam-normal-goodseg.png",
      width: 78%
    ),

    caption: [Grad-CAM for *good* segmentation - *Normal*]
  ),

  figure(
    image(
      "images/gradcam-goodseg-tb-postive.png",
      width: 78%
    ),

    caption: [Grad-CAM for *good* segmentation - *TB*]
  )
)

== Conclusion

Looking at the gradcam heatmap distribution all images have the heat map strong at the left lobe which shows how biased our model is to the left lobe. The amount of heatmap spread was independent to whether it is positive or negative. The Intensity was affected more by the quality of the segmentation.

This shows that good segmentation affects how many neural network get activated on our model and how effectively they are used.

#pagebreak()
#bibliography("ref.bib")
