classdef Basin < handle
	properties (GetAccess = public, SetAccess = private)
		id
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		cluster
	end

	properties (GetAccess = public, SetAccess = private)
		size
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		depth
		volume
	end

	properties (GetAccess = public, SetAccess = private)
		structure
		location
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		peak
		peakValue
		elementIndex
		elementValue
	end

	properties (GetAccess = protected, SetAccess = private)
		clusterization
		cluIndex
		peakIndex
	end

	methods (Access = {?ni.dataset.cluster.Basin, ?ni.dataset.cluster.Clusterization})
		function this = Basin (clusterization)
			if nargin
				n = length(clusterization.basinSize);
				if n==0
					this(:) = [];
				else
					peakIdx = clusterization.peakIndex;
					xyz		= getLocation(clusterization.dataset.space);
					str		= getName(clusterization.dataset.space);
					xyz		= num2cell(xyz(peakIdx,:),2);
					str		= num2cell(str(peakIdx));
					siz		= num2cell(clusterization.basinSize);
					clu		= num2cell(clusterization.clusterMap(peakIdx));
					peakIdx = num2cell(peakIdx);
					id		= num2cell(1:n);

					[this(1:n).id]	= id{:};
					[this.cluIndex]	= clu{:};
					[this.size]		= siz{:};
					[this.structure]= str{:};
					[this.location] = xyz{:};
					[this.peakIndex]= peakIdx{:};
					[this.clusterization] = deal(clusterization);
				end
			end
		end
	end

	methods
		function idx = get.cluster (this)
			idx = this.clusterization.cluster(this.cluIndex);
		end

		function val = get.depth (this)
			val = this.clusterization.basinDepth(this.id);
		end

		function val = get.volume (this)
			val = this.clusterization.basinVolume(this.id);
		end

		function v = get.peak (this)
			v = this.clusterization.peak(this.id);
		end

		function val = get.peakValue (this)
			val = this.clusterization.dataset.data(this.peakIndex);
		end

		function v = get.elementIndex (this)
			v = find(this.clusterization.basinMap == this.id);
		end

		function val = get.elementValue (this)
			val = this.clusterization.dataset.data(this.elementIndex);
		end

		function disp (this)
			if numel(this) > 1
				disp(table(this));
			else
				disp@handle(this);
			end
		end

		function T = table (this)
			ID			= [this.id]';
			Cluster		= [this.cluIndex]';
			Index		= [this.peakIndex]';
			Size		= [this.size]';
			Depth		= [this.depth]';
			Volume		= [this.volume]';
			Structure	= [this.structure]';
			if isempty(this)
				Value	= [];
				Location= zeros(0,3);
			else
				Location= round(cat(1, this.location));
				Value	= this(1).clusterization.dataset.data(Index)';
			end
			T			= table(Cluster, Index, Size, Depth, Volume, Structure, Location, Value, 'RowNames', string(ID));
		end

		function D = dataset (this, roiName)
			arguments
				this(1,:)		ni.dataset.cluster.Basin
				roiName(1,1)	string = string(missing)
			end

			if isempty(this)
				D = ni.dataset.Dataset.empty;
				return;
			end
			if ismissing(roiName)
				roiName = sprintf("basin_%s", join(string([this.id]), "_"));
			end

			space = this(1).clusterization.dataset.space;
			D = ni.dataset.Dataset(ni.types.dimensions.Maps(roiName), space, NaN(1, space.dim));

			for i=1:length(this)
				if i > 1 && this(i).clusterization.dataset.space ~= space
					error('When combining multiple basins, they must come from datasets in the same space.');
				end
				j = this(i).elementIndex;
				D.data(j) = this(i).clusterization.dataset.data(1,j);
			end
			D = applyMask(D);
		end

		function D = label (this, roiName)
			arguments
				this(1,:)		ni.dataset.cluster.Cluster
				roiName(1,1)	string = string(missing)
			end

			if isempty(this)
				D = ni.dataset.Dataset.empty;
				return;
			end
			if ismissing(roiName)
				roiName = sprintf("basin%s", join(string([this.id]), "_"));
			end
			L = ni.types.dimensions.Labels(roiName);
			L.map.label = ni.types.Label([this.id], "basin_" + [this.id]);

			space = this(1).clusterization.dataset.space;
			D = ni.dataset.Dataset(L, space, zeros(1, space.dim, 'uint16'));

			for i=1:length(this)
				if i > 1 && this(i).clusterization.dataset.space ~= space
					error('When combining multiple clusters, they must come from datasets in the same space.');
				end
				j = this(i).elementIndex;
				D.data(j) = this(i).id;
			end
			D = applyMask(D);
		end

		function save (this, roiName)
			arguments
				this(1,1)		ni.dataset.cluster.Basin
				roiName(1,1)	string = string(missing)
			end

			if ismissing(roiName)
				roiName = sprintf("basin%d.dscalar.nii", this.id);
			end
			save(dataset(this), roiName); %#ok<DTSET>
		end
	end
end