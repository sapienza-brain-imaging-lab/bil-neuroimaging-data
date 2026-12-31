function region = selectBasin (this, mask, cluopt, carg, arg)
	arguments
		this(1,1)					ni.dataset.Dataset
		mask(:,:)					logical
		cluopt						ni.dataset.cluster.ClusterizationOptions {mustBeScalarOrEmpty} = ni.dataset.cluster.ClusterizationOptions.empty
		carg.?ni.dataset.cluster.ClusterizationOptions

		% Smoothing (FWHM in mm)
		arg.smoothing(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0

		arg.threshold(1,1)			double {mustBeReal} = 0

		% The number of individual candidate regions to be saved. Set to more
		% than one if you suspect that the group mask contains more than one
		% subregion.
		arg.numRegions(1,1)			double {mustBeInteger, mustBePositive} = 1
		arg.order(1,1)				string {mustBeMember(arg.order, ["x","y","z"])} = "y"

		% The maximum final size of the ROIs. Only the most significant
		% FINALSIZE nodes are kept
		arg.finalSize(1,1)			double {mustBeInteger, mustBePositive} = 1000000
	end

	assert(this.dim(1) == 1, 'Datasets should have one row only.');
	assert(isa(this.space, 'ni.types.dimensions.BrainModel'), 'Datasets must have a brain model.');
	assert(size(mask,2) == this.dim(2), 'Matrix dimensions must agree.');

	% Smooth and/or apply threshold
	if arg.smoothing > 0
		dataset = smooth(this, arg.smoothing);
	else
		dataset = this;
	end
	if arg.threshold > -Inf
		dataset = applyThreshold(dataset, arg.threshold);
	end

	% Clusterize
	carg = namedargs2cell(carg);
	clu = clusterization(dataset, cluopt, carg{:});
	if arg.numRegions > 1
		xyz = getLocation(dataset);
		if arg.order == "x"
			xyz = xyz(:,1);
		elseif arg.order == "y"
			xyz = xyz(:,2);
		else
			xyz = xyz(:,3);
		end
	end

	region = repmat({ni.dataset.Dataset.empty}, 1, size(mask,1));
	for j=1:size(mask,1)
		% Find and order peaks within the region mask
		validPeaks = find(mask(j, clu.peakIndex));
		[~,k] = sort(dataset.data(clu.peakIndex(validPeaks)), 'descend');
		validPeaks = validPeaks(k);

		% Keep only the first numRegions peaks
		validPeaks((arg.numRegions+1):end) = [];
		if isempty(validPeaks)
			continue;
		end

		% Sort peaks by coordinates
		if arg.numRegions > 1
			[~,k] = sort(xyz(clu.peakIndex(validPeaks)));
			validPeaks = validPeaks(k);
		end

		for k=1:length(validPeaks)
			% Get mask for this peak
			peakMask = clu.basinMap == validPeaks(k);

			% Reduce size to maximum FINALSIZE nodes
			if nnz(peakMask) > arg.finalSize
				ind = find(peakMask);
				[~,m] = sort(dataset.data(ind), 'descend');
				ind = ind(m);
				peakMask(ind((arg.finalSize+1):end)) = false;
			end

			% Save resulting region
			data = NaN(1, this.dim(2));
			data(peakMask) = this.data(peakMask);
			region{j}(k) = applyMask(ni.dataset.Dataset(this.rows, this.space, data));
		end
	end

	if size(mask,1) == 1
		region = region{1};
	end
end