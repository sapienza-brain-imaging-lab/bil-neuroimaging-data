function [roiData, roiNames] = extractRegionalData (source, region, params)
	%EXTRACTREGIONALDATA    Extract regional data from a dataset
	%
	%  EXTRACTREGIONALDATA extracts regional data from one or more
	%  datasets, e.g., the time course of one or more regions of interest.
	%  The implementation closely follows REX 2.1 (see credits below), of
	%  which this function is a (gross) over-simplification with an
	%  adaptation to the NI package.
	%
	%  Y = extractRegionalData(D, R) extracts regional data from the
	%  datasets D and the regions R and returns the extracted data in Y. D
	%  specifies one or more datasets as an array of Dataset objects.
	%  R specifies one or more regions as an array of Dataset or Image
	%  objects, or as a cellstr or string array of file names. Given M
	%  datasets and N regions, Y will be a M-by-N cell array, where Y{i,j}
	%  will contain data from the i-th dataset in correspondance to the
	%  j-th region. Y{i,j} will be a numerical array with one row for each
	%  row of the i-th dataset and a column for each extracted component
	%  (see below).
	%
	%  [Y,N] = extractRegionalData(...) will also return a string array N
	%  containing the name of the reported regions, with one item for each
	%  column of Y.
	%
	%  Regions may consist of a label (or "indexed") dataset, where the
	%  contents of each voxel/vertex is a key into a label table, or of a
	%  regular (or "map") dataset, where the contents of each voxel/vertex
	%  is a numerical quantity. Note that the NI package loads datasets as
	%  "indexed" datasets in two cases: "dlabel.nii" files with a CIFTI-2
	%  extension, and regular NIFTI files with the IntentType set to LABEL
	%  and an accompanying text file associating each numerical key to a
	%  name. "Indexed" datasets are internally splitted into a separate
	%  binary mask for each label in the table. In this case, since a
	%  single region dataset contains more than one region, Y will have a
	%  column for each region, not for each dataset. Use N to identify
	%  single regions in the output.
	%
	%  Regular datasets, instead, on the other side, may contain binary
	%  masks or continuous data: you can set a threshold for continuous
	%  data (see below), and/or use these data as voxel-wise weights to be
	%  applied when computing regional data. The typical case is a
	%  thresholded activation map from a localizer scan, used to define a
	%  region of interest, with optional voxel weighting according to the
	%  intensity of activation in the localizer.
	%
	%  extractRegionalData(..., 'param', value, 'param', value, ...) allows
	%  to specify extraction options as follows:
	%
	%    'summary'       the way in which data from each voxel/vertex in
	%                    the region are summarized to generate "regional"
	%                    data (default: 'mean')
	%
	%                    'mean'    average across voxels/vertices
	%                    'wtmean'  weighted average across voxel/vertices,
	%                              where voxelwise values in the region are
	%                              used as weights
	%                    'median'  median across voxel/vertices
	%                    'eigen'   extract N components from a local
	%                              eigenimage analysis (see below for
	%                              further options)
	%                    'wteigen' same as above, but with voxel/vertex
	%                              weighting based on the values in the
	%                              region
	%
	%    'components'    for 'eigen' and 'wteigen': number of components to
	%                    extract (default: 1). This will be the number of
	%                    columns in each cell of Y
	%
	%    'pca'           for 'eigen' and 'wteigen': if true (default), the
	%                    first component represents the mean signal, and
	%                    the next components represent the principal component
	%                    decomposition of the covariance matrix; if false,
	%                    components represent the SVD decomposition of the 
	%                    second moment (X'*X) matrix
	%
	%    'covariates'    for 'eigen' and 'wteigen': a matrix of covariates
	%                    to be regressed out before computing SVD. The
	%                    number of rows in the matrix must be equal to the
	%                    total number or rows across datasets
	%
	%    'scaling'       whether to return raw data ('raw': default), or
	%                    data scaled relative to the whole-brain global
	%                    signal across each dataset ('global') or relative
	%                    to the within-region global signal across each
	%                    dataset ('region')
	%
	%    'erosion'       number of erosion steps to be applied to regions
	%                    before extraction (useful for WM or CSF masks used
	%                    to extract timeseries for denoising)
	%
	%    'roiThreshold'  threshold to be applied to the region data to
	%                    select which voxels/nodes are "within" the region
	%                    (default: 0, i.e., all voxels/nodes with values
	%                    greater than zero are passed)
	%
	%    'maskZeros'     whether to consider zeros in the dataset as
	%                    missing values (default: true for datasets with
	%                    integer data types, which can not represent NaNs)
	%
	%  Version 1.0 (Apr 23, 2022) Gaspare Galati
	%  Based on REX by Sue Whitfield, version 2.1 (06/2009), as distributed
	%  in the CONN toolbox, version 21a

	arguments
		source(1,:)					ni.dataset.Dataset
		region
		params.summary(1,1)			string {mustBeMember(params.summary, ["mean","eigen","wtmean","wteigen","median"])} = "mean"
		params.components(1,1)		double {mustBeInteger, mustBePositive} = 1
		params.pca(1,1)				logical = true
		params.covariates(:,:)		double {mustBeReal, mustBeFinite} = []
		params.scaling(1,1)			string {mustBeMember(params.scaling, ["none","global","region"])} = "none"
		params.erosion(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
		params.roiThreshold(1,1)	double {mustBeReal, mustBeFinite} = 0
		params.maskZeros(1,1)		logical
	end

	if ~sameSpace(source)
		error('The passed datasets are in different spaces.');
	end
	if isempty(source)
		roiData = {};
		roiNames = string.empty;
		return;
	end
	
	if ~isempty(params.covariates)
		n = cat(1, source.dim);
		if size(params.covariates,1) ~= sum(n(:,1))
			error('Mismatched number of scans and covariate datapoints (%d vs. %d)', sum(n(:,1)), size(params.covariates,1));
		end
	end

	[xyzIdx, xyzWeight, roiNames] = load_rois(region, source(1).space, params.roiThreshold, params.erosion);
	roiData = cell(length(source), length(xyzIdx));
	for i=1:length(source)
		for j=1:length(xyzIdx)
			roiData{i,j} = extract_region_data(source(i), xyzIdx{j}, xyzWeight{j}, params);
		end
	end
end

function roiData = extract_region_data (source, xyzIdx, xyzWeight, params)
	roiData = zeros(source.dim(1), 0);
	if isempty(xyzIdx)
		return;
	end

	d = source.data(:, xyzIdx);
	d = double(d);
	if ~isfield(params, 'maskZeros')
		params.maskZeros = isinteger(source.data);
	end
	if params.maskZeros
		d(d == 0) = NaN;
	end
	d(:,all(isnan(d),1)) = [];
	if isempty(d)
		return;
	end

	switch params.summary
		case "mean"
			roiData = mean(d, 2, 'omitnan');
		case "wtmean"
			xyzWeight = repmat(xyzWeight, size(d,1), 1);
			xyzWeight(isnan(d)) = NaN;
			roiData = sum(d .* xyzWeight, 2, 'omitnan') ./ sum(xyzWeight, 2, 'omitnan');
		case "median"
			roiData = median(d, 2, 'omitnan');
		otherwise
			if params.summary == "wteigen"
				d = d .* xyzWeight;
			end

			% Replace NaN with column average values
			dataMean = mean(d, 1, 'omitnan');
			[~,i] = find(isnan(d));
			d(isnan(d)) = dataMean(i);

			% first-step: compute covariance structure
			temp = d - mean(d, 1);
			tdata = temp * temp';

			cov0 = ones(size(tdata,1),1);
			if params.pca
				dataM = sum(temp, 2);
			else
				dataM = [];
			end
			if isempty(params.covariates)
				cov1 = dataM;
			else
				cov1 = [dataM, detrend(params.covariates,'constant')];
			end
			proj = eye(size(tdata,1)) - [cov1, 0*cov0] * pinv([cov1, cov0]); % removes covariates keeping scale unchanged
			tdata = proj * tdata * proj';
			if params.pca
				ncomp = params.components-1;
			else
				ncomp = params.components;
			end
			mincomp = min(size(tdata,2), ncomp);
			try
				[q1,q2] = svd((tdata + tdata')/2);
			catch
				[q1,q2] = svds((tdata + tdata')/2, mincomp);
			end
			if mincomp < ncomp
				q1(end, ncomp)=0;
				q2(ncomp, ncomp)=0;
			end
			roiData = q1(:,1:ncomp) * diag(sqrt(diag(q2(1:ncomp, 1:ncomp))));

			roiBasis = d' * roiData;
			roiBasis = roiBasis * diag(1./max(eps, sqrt(sum(roiBasis.^2, 1))));
			temp = sign(sum(roiBasis,1)) ./ max(eps,sum(abs(roiBasis),1));
			roiData = roiData * diag(temp);

			if params.pca
				roiData = [mean(d, 2), roiData];
			end
			roiData = roiData(:,1:params.components);
	end

	% scaling
	switch params.scaling
		case "global"
			roiData = roiData ./ abs(mean(global_signal(source))) .* 100;
		case "region"
			roiData = roiData ./ abs(mean(roiData(:,1))) .* 100;
	end
end

function [xyzIdx, xyzWeight, roiNames] = load_rois (regions, space, threshold, erosion)
	if ischar(regions)
		regions = string(regions);
	end

	xyzWeight = {};
	xyzIdx = {};
	roiNames = string.empty;
	for i=1:length(regions)
		region = ni.load.dataset(regions(i));
		if isTimeSeries(region)
			error('Time series cannot be used as regions-of-interest.');
		elseif isMap(region)
			[idx, w, n] = resample_map(region, space, threshold, erosion);
		else
			[idx, w, n] = resample_label(region, space, erosion);
		end
		xyzIdx = [xyzIdx, idx]; %#ok<AGROW>
		xyzWeight = [xyzWeight, w]; %#ok<AGROW>
		roiNames = [roiNames, n]; %#ok<AGROW>
	end
end

function [xyzIdx, xyzWeight, roiNames] = resample_map (region, space, threshold, erosion)
	if isempty(region.source) || isempty(region.source.file)
		name = "map";
	else
		name = region.source.file.name;
	end

	mask = region.mask;
	for i=1:erosion
		mask = erode(region, mask);
	end
	mask = ni.dataset.Dataset(region.rows, region.space, double(mask));
	mask = resample(mask, space);
	resdata = resample(region, space);
	data = value(resdata.data) .* value(mask.data);
	mask = data > threshold;

	xyzWeight = {};
	xyzIdx = {};
	roiNames = string.empty;
	for i=1:size(data, 1)
		xyzWeight{end+1} = data(i,mask); %#ok<AGROW>
		xyzIdx{i} = find(mask(i,:)); %#ok<AGROW>
		if region.rows.map(i).name == ""
			roiNames(end+1) = name + "." + i; %#ok<AGROW>
		else
			roiNames(end+1) = name + "." + region.rows.map(i).name; %#ok<AGROW>
		end
	end
end

function [xyzIdx, xyzWeight, roiNames] = resample_label (region, space, erosion)
	if isempty(region.source)
		name = "label";
	else
		name = region.source.file.name;
	end

	region = resample(region, space);

	xyzIdx = {};
	roiNames = string.empty;
	for i=1:region.dim(1)
		if region.rows.map(i).name == ""
			if region.dim(1) == 1
				mapName = name;
			else
				mapName = name + "." + i;
			end
		else
			mapName = region.rows.map(i).name;
		end
		label = region.rows.map(i).label;

		idx = cell(size(label));
		for j=1:length(label)
			mask = region.data(i,:) == label(j).key;
			for k=1:erosion
				mask = erode(region, mask);
			end
			idx{j} = find(mask);
		end
		xyzIdx = [xyzIdx, idx]; %#ok<AGROW>
		roiNames = [roiNames, mapName + "." + [label.name]]; %#ok<AGROW>
	end
	xyzWeight = cellfun(@(x)ones(1,length(x)), xyzIdx, 'UniformOutput', false);
end

function g = global_signal (source)
	% Read and mask raw data
	data = source.data(:,:);
	data(:, ~source.mask) = NaN;

	% Determine if the source dataset is a complete volume
	s = source.space.structure;
	isVolume = isscalar(s) && isa(s, 'ni.types.structures.VoxelSet') ...
		&& isequal(s.voxelList, 1:prod(source.space.volume.numVoxels));

	% Compute global variate and implicitly mask volume data
	if isVolume
		data(data <= mean(data, 2, 'omitnan') / 8) = NaN;
	end
	g = mean(data, 2, 'omitnan');
end

