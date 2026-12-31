classdef Cluster < handle
	properties (GetAccess = public, SetAccess = private)
		id
		size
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
		peakId
	end
	
	methods (Access = {?ni.dataset.cluster.Cluster, ?ni.dataset.cluster.Clusterization})
		function this = Cluster (clusterization)
			if nargin
				n = length(clusterization.clusterSize);
				if n == 0
					this(:) = [];
				else
					peakIdx = clusterization.peakIndex;
					xyz		= getLocation(clusterization.dataset.space);
					str		= getName(clusterization.dataset.space);
					xyz		= num2cell(xyz(peakIdx,:),2);
					str		= num2cell(str(peakIdx));
					siz		= num2cell(clusterization.clusterSize);
					clu		= clusterization.clusterMap(peakIdx);
					peakId	= accumarray(clu', (1:length(peakIdx))', [], @(x){x});
					[~,idx] = unique(clu);
					id		= num2cell(1:n);
					
					[this(1:n).id]	= id{:};
					[this.size]		= siz{:};
					[this.structure]= str{idx};
					[this.location] = xyz{idx};
					[this.clusterization] = deal(clusterization);
					[this.peakId]	= peakId{:};
				end
			end
		end
	end
	
	methods
		function v = get.peak (this)
			v = this.clusterization.peak(this.peakId);
		end
		
		function val = get.peakValue (this)
			val = [this.peak.value];
		end
		
		function v = get.elementIndex (this)
			v = find(this.clusterization.clusterMap == this.id);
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
			Size		= [this.size]';
			NumPeaks	= cellfun(@length, {this.peakId})';
			MainPeak	= cellfun(@(x)x(1), {this.peakId})';
			Structure	= [this.structure]';
			Location	= round(cat(1, this.location));
			if isempty(this)
				Value	= [];
			else
				Value	= this(1).clusterization.dataset.data(this(1).clusterization.peakIndex(MainPeak))';
			end
			T			= table(Size, NumPeaks, MainPeak, Structure, Location, Value, 'RowNames', string(ID));
		end
		
		function D = dataset (this, roiName)
			arguments
				this(1,:)		ni.dataset.cluster.Cluster
				roiName(1,1)	string = string(missing)
			end

			if isempty(this)
				D = ni.dataset.Dataset.empty;
				return;
			end
			if ismissing(roiName)
				roiName = sprintf("cluster_%s", join(string([this.id]), "_"));
			end

			space = this(1).clusterization.dataset.space;
			D = ni.dataset.Dataset(ni.types.dimensions.Maps(roiName), space, NaN(1, space.dim));

			for i=1:length(this)
				if i > 1 && this(i).clusterization.dataset.space ~= space
					error('When combining multiple clusters, they must come from datasets in the same space.');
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
				roiName = sprintf("cluster_%s", join(string([this.id]), "_"));
			end
			L = ni.types.dimensions.Labels(roiName);
			L.map.label = ni.types.Label([this.id], "cluster_" + [this.id]);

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
				this(1,1)		ni.dataset.cluster.Cluster
				roiName(1,1)	string = string(missing)
			end

			if ismissing(roiName)
				roiName = sprintf("cluster%d.dscalar.nii", this.id);
			end
			save(dataset(this), roiName); %#ok<DTSET>
		end
	end
end
