# BIL Neuroimaging Data Toolbox

Read, write and process brain images in MATLAB. Volumes, cortical surfaces and data that combine the two are used in the same way, whatever the format of the file.

- [BIL Neuroimaging Data Toolbox](#bil-neuroimaging-data-toolbox)
	- [Requirements](#requirements)
	- [Datasets](#datasets)
	- [Processing](#processing)
	- [Surfaces](#surfaces)
	- [Regions](#regions)
	- [Clusters](#clusters)
	- [Time series and trials](#time-series-and-trials)
	- [Limits](#limits)
	- [License](#license)

The toolbox is made by the Brain Imaging Laboratory (BIL) of Sapienza University, and is the base of two others:

- [BIL Neuroimaging BIDS Toolbox](https://github.com/sapienza-brain-imaging-lab/bil-neuroimaging-bids), to find images in BIDS datasets
- [BIL Neuroimaging Analysis Toolbox](https://github.com/sapienza-brain-imaging-lab/bil-neuroimaging-analysis), for statistical analyses

## Requirements

- MATLAB R2024b or later
- [Data Handle Toolbox](https://github.com/sapienza-brain-imaging-lab/matlab-data-handles), [Streaming I/O Toolbox](https://github.com/sapienza-brain-imaging-lab/matlab-streams), [Serialization Toolbox](https://github.com/sapienza-brain-imaging-lab/matlab-serialization) and [Simple Log Toolbox](https://github.com/sapienza-brain-imaging-lab/matlab-simple-log)
- Image Processing Toolbox, only for the clusters, the peaks and the borders of volumes
- [SPM](https://www.fil.ion.ucl.ac.uk/spm/), only to align an image to a template or to remove the face, and to smooth volumes without the Image Processing Toolbox

## Datasets

A dataset is a matrix with one row for each map or time point, and one column for each voxel or node of a surface. It knows where each column is in the brain:

```matlab
volume = ni.space.volume.Volume([40, 48, 40]);
volume.matrix = [4 0 0 -80; 0 4 0 -112; 0 0 4 -60; 0 0 0 1];   % from voxels to mm
maps = ni.types.dimensions.Maps(["first", "second"]);

D = ni.dataset.Dataset(maps, brainModel(volume), randn(2, volume.numNodes));
save(D, "maps.nii.gz");
```

```matlab
D = ni.load.dataset("maps.nii.gz");
D.dim                        % 2 maps, 76800 voxels
values = D.data(1,:);        % the first map
xyz = getLocation(D);        % the position of each voxel, in mm
```

These files can be read and written:

| Format              | Extensions                                           |
| ------------------- | ---------------------------------------------------- |
| NIfTI-1 and NIfTI-2 | `.nii`, `.nii.gz`                                    |
| CIFTI-2             | `.dscalar.nii`, `.dtseries.nii`, `.dlabel.nii`       |
| GIFTI               | `.surf.gii`, `.func.gii`, `.shape.gii`, `.label.gii` |

Data are read from the file only when they are needed. `ni.load.image` gives access to the header.

## Processing

```matlab
S = smooth(D, 8);                     % FWHM in mm
first = extract(D, Rows=1);
T = applyThreshold(first, 2);

small = ni.space.volume.Volume([20, 24, 20]);
small.matrix = [8 0 0 -80; 0 8 0 -112; 0 0 8 -60; 0 0 0 1];
R = resample(D, small);
```

These functions give a new dataset, and leave the first as it is.

## Surfaces

```matlab
[x, y] = meshgrid(0:20);
mesh = ni.space.surface.Mesh([x(:), y(:), zeros(numel(x), 1)], delaunay(x(:), y(:)));
mesh.brainStructure = "CortexLeft";
mesh.geometricType = "MidThickness";
save(mesh, "left.surf.gii");

mesh = ni.load.surface("left.surf.gii");
area = nodeArea(mesh);
distance = distancesWithin(mesh, 5, 1);    % along the surface, from node 1

D2 = ni.dataset.Dataset(maps, brainModel(mesh), randn(2, mesh.numNodes));
save(D2, "left.func.gii");
```

## Regions

A region is defined by a shape, a map or the labels of an atlas, and can be applied to any dataset:

```matlab
region = ni.region.Sphere;
region.name = "V5";
region.center = [-44, -70, 4];
region.radius = 8;

mask = getMask(region, D.space);
signal = extract(region, D, summaryFcn="mean");
signal.data                                 % one value for each map
save(region, "V5.nii");

region = ni.load.regions("V5.nii");
```

`summaryFcn` can also be `"median"` or `"eigen"`, for the principal components. `ni.region.And`, `ni.region.Or` and `ni.region.Xor` combine regions.

## Clusters

```matlab
C = clusterization(applyThreshold(first, 2));
C.cluster(1)          % size, position and peak
[size, index] = max(C.clusterSize);
```

## Time series and trials

`ni.glm.fmri.TrialList` is a list of trials with their type, onset and duration, as in the `events.tsv` files of BIDS:

```matlab
events = table([10; 30; 50; 70], [5; 5; 5; 5], ["face"; "house"; "face"; "house"], ...
	VariableNames=["onset", "duration", "trial_type"]);
trials = ni.glm.fmri.TrialList(events);
trials.condition              % "face" "house"

% Each condition follows all the others the same number of times
trials = ni.glm.fmri.TrialList.balanced(["face", "house", "body", "tool", "car", "word"]);
```

`ni.reference.dataset.TimeSeries` joins the file of a functional scan and its trials, and is where the Analysis Toolbox starts from:

```matlab
time = ni.types.dimensions.Series(100);
time.step = 2;                % seconds
save(ni.dataset.Dataset(time, brainModel(small), randn(100, small.numNodes)), "bold.nii.gz");

scan = ni.reference.dataset.TimeSeries("bold.nii.gz", "run 1", protocol=ni.glm.fmri.Protocol(events));
scan.numFrames
```

## Limits

- NIfTI files do not keep the names of the maps. Use a CIFTI file (`.dscalar.nii`) to keep them, also for whole volumes.
- `show`, `browse` and `render` need the user interface of the laboratory, not yet public. `paradigm` and `glm` need the Analysis Toolbox. Without them, an error says what is missing.

## License

Copyright (C) 2026 Brain Imaging Laboratory

This project is free software, licensed under the GNU General Public License, version 2 or (at your option) any later version - see the [LICENSE](toolbox/LICENSE) file for details.

Some functions are modified from [SPM](https://www.fil.ion.ucl.ac.uk/spm/), by the Wellcome Centre for Human Neuroimaging, that has the same license. One function comes from [VTK](https://vtk.org), with [its license](toolbox/third-party-licenses.txt).

The geodesic distances are computed by a MEX file with the [exact geodesic algorithm](https://code.google.com/archive/p/geodesic) by Danil Kirsanov, that has [its own licenses](toolbox/%2Bni/%2Bspace/%2Bsurface/private/license.txt) (MIT and BSD 2-Clause). Its code is in `source`.
