classdef Map < ni.region.Region
	properties (Access = public)
		map				ni.reference.dataset.Map {mustBeScalarOrEmpty}
	end
	
	methods
		function this = Map (map)
			if isempty(map)
				this(:) = [];
				return;
			end
			if isa(map(1), 'ni.reference.dataset.Map')
				this.map = map(1);
			else
				this.map = ni.reference.dataset.Map(map(1));
			end
			if isempty(this.map.map)
				this.name = this.map.name;
			else
				this.name = this.map.map(1);
			end
			for i=2:numel(map)
				this(i) = ni.region.Map(map(i)); %#ok<AGROW>
			end
		end
	end
	
	methods (Access = protected)
		function space = defaultSpace (~)
			space = ni.space.volume.Volume;
		end

		function [weight, value] = applyRegion (this, space)
			if isempty(this.map)
				weight = zeros(1, space.dim);
				value = weight;
			else
				[weight, value] = regionWeights(getDataset(this.map), space);
			end
		end
	end
end