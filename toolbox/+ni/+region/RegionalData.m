classdef RegionalData < handle
	properties (Access = public, AbortSet, Dependent)
		dataset(1,1)			ni.types.Dataset
	end

	properties (Access = public, AbortSet)
		region(1,1)				ni.region.Region = ni.region.Sphere
		extractionOptions(1,1)	ni.region.ExtractionOptions
		summaryOptions(1,1)		ni.region.SummaryOptions
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		data
	end

	properties (Access = private, Transient)
		prDataset
		prRegion
		prData
		prEigenImage
	end

	events (ListenAccess = public, NotifyAccess = private)
		DataUpdated
	end

	methods
		function this = RegionalData (dataset, region, eoptions, soptions, earg, sarg)
			arguments
				dataset(1,1)	ni.types.Dataset
				region(1,:)		ni.region.Region
				eoptions(1,1)	ni.region.ExtractionOptions = ni.region.ExtractionOptions
				soptions(1,:)	ni.region.SummaryOptions = ni.region.SummaryOptions
				earg.?ni.region.ExtractionOptions
				sarg.summaryFcn(1,1)	string
				sarg.numComponents(1,1)	double {mustBeInteger, mustBePositive}
			end

			if isscalar(soptions)
				soptions = repmat(soptions, size(region));
			else
				assert(length(soptions) == length(region), 'Matrix dimensions must agree.');
			end
			if isempty(region)
				this(:) = [];
				return;
			end

			fn = fieldnames(earg);
			for i=1:length(fn)
				eoptions.(fn{i}) = earg.(fn{i});
			end
			fn = fieldnames(sarg);
			for i=1:length(fn)
				[soptions.(fn{i})] = deal(sarg.(fn{i}));
			end

			this.dataset			= dataset;
			this.region				= region(1);
			this.extractionOptions	= eoptions;
			this.summaryOptions		= soptions(1);
			for i=2:length(region)
				this(i) = ni.region.RegionalData(dataset, region(i), eoptions, soptions(i)); %#ok<AGROW>
			end
		end

		function dataset = get.dataset (this)
			dataset = this.prDataset;
		end

		function set.dataset (this, dataset)
			this.prDataset = dataset;
			resetRegion(this);
		end

		function set.region (this, region)
			this.region = region;
			resetRegion(this);
		end

		function set.extractionOptions (this, options)
			this.extractionOptions = options;
			resetRegion(this);
		end

		function set.summaryOptions (this, options)
			this.summaryOptions = options;
			resetExtraction(this);
		end

		function signal = get.data (this)
			extract(this);
			signal = this.prData;
		end

		function D = eigenimages (this)
			if this.summaryOptions.summaryFcn == "eigen"
				extract(this);
				if isnumeric(this.prEigenImage)
					space = this.prRegion.space;
					n = size(this.prEigenImage, 2);
					v = zeros(n, space.dim);
					v(:, this.prRegion.mask) = this.prEigenImage';
					this.prEigenImage = ni.dataset.Dataset(ni.types.dimensions.Maps("eigen" + (1:n)), ...
						space, v);
				end
				D = this.prEigenImage;
			else
				D = ni.dataset.Dataset.empty;
			end
		end

		function [varargout] = save (this, fileName)
			arguments
				this(1,:)		ni.region.RegionalData
				fileName(1,1)	string = string(missing)
			end

			if isempty(this)
				return
			end

			datasets = [this.dataset];
			rows = unique(datasets.rows);
			if ~isscalar(rows)
				error('You cannot save together regional data coming from datasets with incompatible row dimensions.');
			end

			parcels = cell(size(this));
			for i=1:length(this)
				n = size(this(i).data, 2);
				if n == 1
					parcels{i} = this(i).region.name;
				else
					parcels{i} = this(i).region.name + string(1:n);
				end
			end
			space = ni.types.dimensions.Parcels(ni.types.structures.Parcel([parcels{:}]));

			D = ni.dataset.Dataset(rows, space, cat(2, this.data));

			if ismissing(fileName)
				varargout = {D};
			else
				if rows.type == ni.types.dimensions.DimensionType.Series
					extension = ".ptseries.nii";
				else
					extension = ".pscalar.nii";
				end
				if ~endsWith(fileName, extension)
					if contains(fileName, '.')
						fileName = extractBefore(fileName, '.');
					end
					fileName = fileName + extension;
				end
				save(D, fileName);
				if nargout
					varargout = {D};
				end
			end
		end
	end

	methods (Access = private)
		function resetRegion (this)
			this.prRegion = [];
			this.prData = [];
		end

		function resetExtraction (this)
			this.prData = [];
		end

		function extract (this)
			if isempty(this.prRegion)
				D = getDataset(this.prDataset);
				resample(this, D);
				fetch(this, D);
			elseif isempty(this.prData)
				fetch(this, getDataset(this.prDataset));
			end
		end

		function resample (this, dataset)
			% Apply region to dataset space
			this.prRegion = apply(this.region, dataset, this.extractionOptions);
		end

		function fetch (this, dataset)
			% Fetch element-wise data
			signal = dataset.data(:, this.prRegion.mask);

			% Summary element-wise data
			weight = this.prRegion.data(this.prRegion.mask);
			[this.prData, this.prEigenImage] = summarize(this.summaryOptions, signal, weight);
			notify(this, 'DataUpdated');
		end
	end
end

