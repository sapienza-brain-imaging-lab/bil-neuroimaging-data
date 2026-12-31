classdef Peak < handle
	properties (GetAccess = public, SetAccess = private)
		id
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		cluster
	end
	
	properties (GetAccess = public, SetAccess = private)
		index
		structure
		location
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		value
	end
	
	properties (GetAccess = protected, SetAccess = private)
		clusterization
	end
	
	methods (Access = {?ni.dataset.cluster.Peak, ?ni.dataset.cluster.Clusterization})
		function this = Peak (clusterization)
			if nargin
				idx	= clusterization.peakIndex;
				n	= length(idx);
				if n == 0
					this(:) = [];
				else
					xyz	= getLocation(clusterization.dataset.space);
					xyz = xyz(idx,:);
					xyz = num2cell(xyz,2);
					str = getName(clusterization.dataset.space);
					str = num2cell(str(idx));
					id	= num2cell(1:n);
					idx	= num2cell(idx);
					[this(1:n).id]	= id{:};
					[this.index]	= idx{:};
					[this.structure]= str{:};
					[this.location]	= xyz{:};
					[this.clusterization]	= deal(clusterization);
				end
			end
		end
	end
	
	methods
		function idx = get.cluster (this)
			idx = this.clusterization.cluster(this.clusterization.clusterMap(this.index));
		end
		
		function val = get.value (this)
			val = this.clusterization.dataset.data(this.index);
		end
		
		function disp (this)
			if numel(this) > 1
				disp(table(this));
			else
				disp@handle(this);
			end
		end
		
		function T = table (this)
			Index		= [this.index]';
			Structure	= [this.structure]';
			if isempty(this)
				Location= zeros(0,3);
				Cluster	= [];
				Value	= [];
			else
				Location= round(cat(1, this.location));
				Cluster	= this(1).clusterization.clusterMap(Index)';
				Value	= this(1).clusterization.dataset.data(Index)';
			end
			T			= table(Cluster, Index, Structure, Location, Value, 'RowNames', string([this.id])');
		end
	end
end
