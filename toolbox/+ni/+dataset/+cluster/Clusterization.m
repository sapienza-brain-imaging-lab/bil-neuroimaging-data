classdef Clusterization < ni.types.internal.LinkedObject
	properties (GetAccess = public, SetAccess = private)
		dataset
	end

	properties (Access = public, Dependent, AbortSet)
		options(1,1)				ni.dataset.cluster.ClusterizationOptions
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		cluster
		clusterMap
		clusterSize

		peak
		peakMap
		peakIndex

		basin
		basinMap
		basinSize
		basinDepth
		basinVolume
	end

	properties (Access = private)
		geometry
		prOptions					= ni.dataset.cluster.ClusterizationOptions

		prCluster(1,:)				ni.dataset.cluster.Cluster
		prClusterMap
		prClusterSize

		prClusterPeak(1,:)			ni.dataset.cluster.Peak
		prClusterPeakMap
		prClusterPeakIndex
		prClusterPeakAssignment

		prValidClusters
		prValidPeaks
		prValidBasins

		prBasin(1,:)				ni.dataset.cluster.Basin
		prBasinMap
		prBasinSize
		prBasinDepth
		prBasinVolume

		origClusterMap
		origClusterSize
		origPeakIndex

		origBasinMap
		origBasinSize
		filtBasinMap
		filtBasinSize
		filtBasinDepth
		filtBasinVolume

		listener
	end

	events (ListenAccess = public, NotifyAccess = private)
		ClusterizationChanged
	end

	methods
		function this = Clusterization (dataset, options, arg)
			arguments
				dataset(1,1)	{mustBeA(dataset, ["ni.dataset.Dataset","ni.dataset.Map"])}
				options			ni.dataset.cluster.ClusterizationOptions {mustBeScalarOrEmpty} = ni.dataset.cluster.ClusterizationOptions.empty
				arg.?ni.dataset.cluster.ClusterizationOptions
			end

			if isa(dataset, 'ni.dataset.Dataset')
				geometry = getGeometry(dataset.space);
				if ~hasBrainModel(dataset)
					error("You can only clusterize datasets which hold brain models.");
				end
				if ~isMap(dataset) || dataset.dim(1) ~= 1
					error("You can only clusterize datasets which contain a single scalar map.");
				end
			else
				geometry = dataset.space;
			end


			this = this@ni.types.internal.LinkedObject(dataset);
			this.dataset = dataset;
			this.geometry = geometry;
			listen(this, 'DataChanged', @this.resetClusterization);

			if ~isempty(options)
				this.prOptions = options;
			end
			arg = namedargs2cell(arg);
			if ~isempty(arg)
				this.prOptions = ni.dataset.cluster.ClusterizationOptions(arg{:});
			end
		end

		function options = get.options (this)
			options = this.prOptions;
		end

		function set.options (this, options)
			modified = false;
			if options.threshold ~= this.prOptions.threshold
				resetClusterization(this);
				modified = true;
			end
			if options.minClusterExtent ~= this.prOptions.minClusterExtent
				resetClusterFiltering(this);
				modified = true;
			end
			if options.minPeakDistance ~= this.prOptions.minPeakDistance
				resetPeakFiltering(this);
				modified = true;
			end
			if options.minBasinSize ~= this.prOptions.minBasinSize ...
					|| options.minBasinDepth ~= this.prOptions.minBasinDepth ...
					|| options.minBasinVolume ~= this.prOptions.minBasinVolume
				resetBasinFiltering(this);
				modified = true;
			end
			this.prOptions = options;
			if modified
				notify(this, 'ClusterizationChanged');
			end
		end

		function cluster = get.cluster (this)
			updateClusterFiltering(this);
			if isempty(this.prCluster)
				this.prCluster = makeClusterObject(this);
			end
			cluster = this.prCluster;
		end

		function clusterMap = get.clusterMap (this)
			updateClusterFiltering(this);
			clusterMap = this.prClusterMap;
		end

		function clusterSize = get.clusterSize (this)
			updateClusterFiltering(this);
			clusterSize = this.prClusterSize;
		end

		function peak = get.peak (this)
			updatePeakMap(this);
			if isempty(this.prClusterPeak)
				this.prClusterPeak = makePeakObject(this);
			end
			peak = this.prClusterPeak;
		end

		function peakMap = get.peakMap (this)
			updatePeakMap(this);
			peakMap = this.prClusterPeakMap;
		end

		function peakIndex = get.peakIndex (this)
			updatePeakMap(this);
			peakIndex = this.prClusterPeakIndex;
		end

		function basin = get.basin (this)
			updateClusterBasinFiltering(this);
			if isempty(this.prBasin)
				this.prBasin = makeBasinObject(this);
			end
			basin = this.prBasin;
		end

		function basinMap = get.basinMap (this)
			updateClusterBasinFiltering(this);
			basinMap = this.prBasinMap;
		end

		function basinSize = get.basinSize (this)
			updateClusterBasinFiltering(this);
			basinSize = this.prBasinSize;
		end

		function basinDepth = get.basinDepth (this)
			ensureBasinMetrics(this);
			basinDepth = this.prBasinDepth;
		end

		function basinVolume = get.basinVolume (this)
			ensureBasinMetrics(this);
			basinVolume = this.prBasinVolume;
		end

		function dset = clusterMapDataset (this, arg)
			arguments
				this(1,:)		ni.dataset.cluster.Clusterization
				arg.label(1,1)	logical = false
			end

			if arg.label
				dset = ni.reference.dataset.Label.empty;
				for i=1:length(this)
					ref = getReference(this(i).dataset);
					name = ref.name + "Clusters";
					rows = ni.types.dimensions.Labels(name);
					n = length(this(i).cluster);
					rows.map.label = ni.types.Label(1:n, "Cluster_" + (1:n));
					D = ni.dataset.Dataset(rows, this(i).dataset.space, this(i).clusterMap);
					dset(i) = ni.reference.dataset.Label(D, name);
				end
			else
				dset = ni.reference.dataset.Map.empty;
				for i=1:length(this)
					ref = getReference(this(i).dataset);
					name = ref.name + "Clusters";
					D = ni.dataset.Dataset(ni.types.dimensions.Maps(name), this(i).dataset.space, uint8(this(i).clusterMap > 0));
					dset(i) = ni.reference.dataset.Map(D, name);
				end
			end
		end

		function dset = basinMapDataset (this, arg)
			arguments
				this(1,:)		ni.dataset.cluster.Clusterization
				arg.label(1,1)	logical = false
			end

			if arg.label
				dset = ni.reference.dataset.Label.empty;
				for i=1:length(this)
					ref = getReference(this(i).dataset);
					name = ref.name + "Basins";
					rows = ni.types.dimensions.Labels(name);
					n = length(this(i).basin);
					rows.map.label = ni.types.Label(1:n, "Basin_" + (1:n));
					D = ni.dataset.Dataset(rows, this(i).dataset.space, this(i).basinMap);
					dset(i) = ni.reference.dataset.Label(D, name);
				end
			else
				dset = ni.reference.dataset.Map.empty;
				for i=1:length(this)
					ref = getReference(this(i).dataset);
					name = ref.name + "Basins";
					D = ni.dataset.Dataset(ni.types.dimensions.Maps(name), this(i).dataset.space, uint8(this(i).basinMap > 0));
					dset(i) = ni.reference.dataset.Map(D, name);
				end
			end
		end

		function cluster = getCluster (this, location)
			arguments
				this(1,1)		ni.dataset.cluster.Clusterization
				location(:,3)	double {mustBeReal}
			end

			cluster = this.cluster;
			cluster(:) = [];

			[distance, index] = nearestIndex(this, location);
			index = index(distance <= 1);

			if ~isempty(index)
				clusterIndex = this.clusterMap(index);
				if clusterIndex > 0
					cluster = this.cluster(clusterIndex);
				end
			end
		end

		function basin = getBasin (this, location)
			arguments
				this(1,1)		ni.dataset.Dataset
				location(1,3)	double {mustBeReal}
			end

			basin = this.basin;
			basin(:) = [];

			[distance, index] = nearestIndex(this, location);
			index = index(distance <= 1);

			if ~isempty(index)
				basinIndex = this.basinMap(index);
				if basinIndex > 0
					basin = this.basin(basinIndex);
				end
			end
		end
	end

	methods (Access = protected)
		% Clusterization -> ClusterFiltering -> PeakMap
		%                                    -> ClusterBasinFiltering
		%                -> PeakFiltering    -> BasinFiltering -> ClusterBasinFiltering
		%                                                      -> PeakMap
		%                -> Watershed        -> BasinFiltering -> ClusterBasinFiltering
		%                                                      -> PeakMap

		function resetClusterization (this, ~, ~)
			this.origClusterMap = [];
			this.origPeakIndex = [];
			this.origClusterSize = [];
			resetWatershed(this);
			resetClusterFiltering(this);
			resetPeakFiltering(this);
			notify(this, 'ClusterizationChanged');
		end

		function resetWatershed (this)
			this.origBasinMap = [];
			this.origBasinSize = [];
			resetBasinFiltering(this);
		end

		function resetClusterFiltering (this)
			this.prValidClusters = [];
			this.prClusterMap = [];
			this.prClusterSize = [];
			resetPeakMap(this);
			resetClusterBasinFiltering(this);
		end

		function resetPeakFiltering (this)
			this.prValidPeaks = [];
			this.prClusterPeakAssignment = [];
			resetBasinFiltering(this);
		end

		function resetBasinFiltering (this)
			this.prValidBasins = [];
			this.filtBasinMap = [];
			this.filtBasinSize = [];
			this.filtBasinDepth = [];
			this.filtBasinVolume = [];
			resetClusterBasinFiltering(this);
			resetPeakMap(this);
		end

		function resetPeakMap (this)
			this.prClusterPeakMap = [];
			this.prClusterPeakIndex = [];
			delete(this.prCluster);
			this.prCluster(:) = [];
			delete(this.prClusterPeak);
			this.prClusterPeak(:) = [];
		end

		function resetClusterBasinFiltering (this)
			this.prBasinMap = [];
			this.prBasinSize = [];
			this.prBasinDepth = [];
			this.prBasinVolume = [];
			delete(this.prBasin);
			this.prBasin(:) = [];
		end

		function flag = mustFilterBasins (this)
			flag = this.prOptions.minBasinSize > 0 || this.prOptions.minBasinDepth > 0 || this.prOptions.minBasinVolume > 0;
		end

		function updateClusterization (this)
			% Clusterization is invoked when either data or thresholds change
			if isempty(this.origClusterMap)
				[this.origClusterMap, this.origPeakIndex] = clusterize(this.geometry, getData(this));
				this.origClusterSize = accumarray(this.origClusterMap(this.origClusterMap > 0)', 1)';
			end
		end

		function updateClusterFiltering (this)
			% Cluster filtering is invoked when options.minClusterExtent changes
			if isempty(this.prClusterMap)
				updateClusterization(this);
				this.prValidClusters = findValidClusters(this, this.origClusterSize);
				if all(this.prValidClusters)
					this.prClusterMap = this.origClusterMap;
				else
					[~, this.prClusterMap] = ismember(this.origClusterMap, find(this.prValidClusters));
				end
				this.prClusterSize = this.origClusterSize(this.prValidClusters);
			end
		end

		function valid = findValidClusters (this, clusterSize)
			% Which clusters are large enough
			valid = clusterSize >= this.prOptions.minClusterExtent;
		end

		function updatePeakFiltering (this)
			% Peak filtering is invoked when options.minPeakDistance changes
			if isempty(this.prValidPeaks)
				updateClusterization(this);
				this.prValidPeaks = true(size(this.origPeakIndex));
				this.prClusterPeakAssignment = zeros(0,2);
				if this.prOptions.minPeakDistance > 0
					[c,~,cind] = unique(this.origClusterMap(this.origPeakIndex));
					for i=1:length(c)
						cpeak	= find(i==cind);
						dist	= distance(this.geometry, this.origPeakIndex(cpeak));
						n		= length(cpeak);
						cvalid	= true(1,n);
						k		= 0;
						for j=1:n-1
							kk = n-j;
							if cvalid(j)
								tooClose = j + find(dist(k+(1:kk)) < this.prOptions.minPeakDistance);
								if ~isempty(tooClose)
									cvalid(tooClose) = false;
									tooClose = cpeak(tooClose);
									tooClose(:,2) = cpeak(j);
									this.prClusterPeakAssignment = [this.prClusterPeakAssignment; tooClose];
								end
							end
							k = k + kk;
						end
						this.prValidPeaks(cpeak) = cvalid;
					end
				end
			end
		end

		function updatePeakMap (this)
			% Peak map updating is invoked after either cluster filtering
			% or peak filtering
			if isempty(this.prClusterPeakMap)
				updateClusterFiltering(this);
				validPeaks = this.prValidClusters(this.origClusterMap(this.origPeakIndex))';

				if mustFilterBasins(this)
					updateBasinFiltering(this);
					validPeaks = validPeaks & this.prValidBasins;
				else
					updatePeakFiltering(this);
					validPeaks = validPeaks & this.prValidPeaks;
				end

				this.prClusterPeakIndex = this.origPeakIndex(validPeaks);
				n = length(this.prClusterPeakIndex);
				this.prClusterPeakMap = zeros(1, this.geometry.numNodes, chooseClass(n));
				this.prClusterPeakMap(this.prClusterPeakIndex) = 1:n;
			end
		end

		function updateWatershed (this)
			% Watershed is invoked when either data or thresholds change
			if isempty(this.origBasinMap)
				updateClusterization(this);
				this.origBasinMap = watershed(this.geometry, getData(this), this.origPeakIndex);
				this.origBasinSize = accumarray(this.origBasinMap(this.origBasinMap > 0)', 1)';
			end
		end

		function updateBasinFiltering (this)
			if isempty(this.prValidBasins)
				updatePeakFiltering(this);
				updateWatershed(this);
				this.prValidBasins		= this.prValidPeaks;
				this.filtBasinMap		= this.origBasinMap;
				this.filtBasinDepth		= [];
				this.filtBasinVolume	= [];
				if isempty(this.prClusterPeakAssignment)
					this.filtBasinSize		= this.origBasinSize;
				else
					for i=1:size(this.prClusterPeakAssignment,1)
						collapseBasinTo(this, this.prClusterPeakAssignment(i,1), this.prClusterPeakAssignment(i,2));
					end
					this.filtBasinSize = accumarray(this.filtBasinMap(this.filtBasinMap > 0)', 1, [length(this.origBasinSize), 1])';
				end

				if mustFilterBasins(this)
					log.info('Collapsing basins...');
					[this.filtBasinDepth, this.filtBasinVolume] = measureBasin(this, this.filtBasinMap, 1:length(this.origBasinSize), this.origPeakIndex);

					% Recursively collapse basins, starting from the one with the
					% minimum size/depth/volume
					done = false(size(this.filtBasinSize));
					while any(~done & this.filtBasinSize < this.prOptions.minBasinSize)
						idx = find(~done);
						[~, basinIndex] = min(this.filtBasinSize(idx));
						basinIndex = idx(basinIndex);
						collapseBasin(this, basinIndex);
						done(basinIndex) = true;
					end
					done(:) = false;
					while any(~done & this.filtBasinDepth < this.prOptions.minBasinDepth)
						idx = find(~done);
						[~, basinIndex] = min(this.filtBasinDepth(idx));
						basinIndex = idx(basinIndex);
						collapseBasin(this, basinIndex);
						done(basinIndex) = true;
					end
					done(:) = false;
					while any(~done & this.filtBasinVolume < this.prOptions.minBasinVolume)
						idx = find(~done);
						[~, basinIndex] = min(this.filtBasinVolume(idx));
						basinIndex = idx(basinIndex);
						collapseBasin(this, basinIndex);
						done(basinIndex) = true;
					end
					log.info('Collapsing basins complete');
				end
			end
		end

		function updateClusterBasinFiltering (this)
			if isempty(this.prBasinMap)
				updateClusterFiltering(this);
				updateBasinFiltering(this);

				largeEnough				= this.prValidClusters(this.origClusterMap(this.origPeakIndex))';
				validPeaks				= this.prValidBasins & largeEnough;
				[~, this.prBasinMap]	= ismember(this.filtBasinMap, find(validPeaks));
				this.prBasinSize		= this.filtBasinSize(validPeaks);
				if ~isempty(this.filtBasinDepth)
					this.prBasinDepth	= this.filtBasinDepth(validPeaks);
					this.prBasinVolume	= this.filtBasinVolume(validPeaks);
				end
			end
		end

		function ensureBasinMetrics (this)
			updateClusterBasinFiltering(this);
			if isempty(this.prBasinDepth)
				[this.filtBasinDepth, this.filtBasinVolume] = measureBasin(this, this.filtBasinMap, 1:length(this.origBasinSize), this.origPeakIndex);
				largeEnough			= this.prValidClusters(this.origClusterMap(this.origPeakIndex))';
				validPeaks			= this.prValidPeaks & largeEnough;
				this.prBasinDepth	= this.filtBasinDepth(validPeaks);
				this.prBasinVolume	= this.filtBasinVolume(validPeaks);
			end
		end

		function cluster = makeClusterObject (this)
			cluster = ni.dataset.cluster.Cluster(this);
		end

		function peak = makePeakObject (this)
			peak = ni.dataset.cluster.Peak(this);
		end

		function basin = makeBasinObject (this)
			basin = ni.dataset.cluster.Basin(this);
		end

		function data = getRawData (this)
			data = this.dataset.data(:)';
		end

		function mask = getMask (this)
			mask = this.dataset.mask(:)';
		end
	end

	methods (Access = private)
		function [depth, volume] = measureBasin (this, basinMap, basinIdx, peakIndex)
			data = getData(this);
			data(~getMask(this)) = -Inf;
			depth = zeros(size(basinIdx));
			volume = zeros(size(basinIdx));
			for i=1:length(basinIdx)
				basinMask = basinMap == basinIdx(i);
				if ~any(basinMask)	% Already collapsed to another basin
					continue;
				end
				maxBoundary = max(data(dilate(this.geometry, basinMask) & ~basinMask));
				if isempty(maxBoundary) || isinf(maxBoundary)
					% Isolated basin: there is nothing around it, or only
					% elements outside the mask, whose value is -Inf here
					maxBoundary = min(data(basinMask)) - 1e-5;
				end
				depth(i) = data(peakIndex(basinIdx(i))) - maxBoundary;
				basinMask(basinMask) = data(basinMask) > maxBoundary;
				volume(i) = sum(data(basinMask) - maxBoundary);
			end
		end

		function collapseBasin (this, sourceBasin)
			sourceBasinMask = this.filtBasinMap == sourceBasin;
			destBasin = selectBestAdjacentBasin(this, sourceBasinMask);
			if ~isempty(destBasin)
				collapseBasinTo(this, sourceBasin, destBasin, sourceBasinMask);
				this.filtBasinSize(destBasin) = sum(this.filtBasinMap == destBasin);
				[this.filtBasinDepth(destBasin), this.filtBasinVolume(destBasin)] = measureBasin(this, this.filtBasinMap, destBasin, this.origPeakIndex);
				this.prValidBasins (sourceBasin) = false;
			end
		end

		function collapseBasinTo (this, sourceBasin, destBasin, sourceBasinMask)
			if nargin < 4
				sourceBasinMask = this.filtBasinMap == sourceBasin;
			end
			destBasinMask	= this.filtBasinMap == destBasin;
			boundaryMask	= dilate(this.geometry, sourceBasinMask) & dilate(this.geometry, destBasinMask) & getMask(this);
			this.filtBasinMap(sourceBasinMask | boundaryMask) = destBasin;
		end

		function basinIdx = selectBestAdjacentBasin (this, basinMask)
			% Get the basin border elements
			basinBoundary	= dilate(this.geometry, basinMask) & ~basinMask & getMask(this);
			if ~any(basinBoundary)
				% Cannot proceed, because this is an isolated basin
				basinIdx = [];
				return;
			end

			% Find the highest boundary element and the adjacent elements in
			% the adjacent clusters
			basinBoundaryIdx	= find(basinBoundary);
			[~,j]				= sort(getData(this, basinBoundary), 'descend');
			for k=1:length(j)
				basinBoundary(:)	= false;
				basinBoundary(basinBoundaryIdx(j(k))) = true;
				neighbour			= dilate(this.geometry, basinBoundary) & this.filtBasinMap > 0 & ~basinMask;
				if any(neighbour)
					break;
				end
			end
			if ~any(neighbour)
				% Should not happen
				basinIdx = [];
				return;
			end

			% Take the adjacent node with the highest value to
			% determine the cluster to which to collapse
			neighbourIdx		= find(neighbour);
			[~,j]				= max(getData(this, neighbour));
			basinIdx			= this.filtBasinMap(neighbourIdx(j));
		end

		function data = getData (this, idx)
			data = getRawData(this);
			data(~getMask(this)) = NaN;
			data(data < this.prOptions.threshold) = NaN;
			if nargin > 1
				data = data(idx);
			end
		end
	end
end

function dataType = chooseClass (n)
	if n <= intmax('uint8')
		dataType = 'uint8';
	elseif n <= intmax('uint16')
		dataType = 'uint16';
	elseif n <= intmax('uint32')
		dataType = 'uint32';
	else
		dataType = 'double';
	end
end
