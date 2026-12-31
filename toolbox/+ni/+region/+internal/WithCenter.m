classdef (Abstract) WithCenter < ni.region.Region
	properties (Access = public)
		center(1,3)		double {mustBeReal, mustBeFinite} = [0 0 0]
		moveCenter(1,1)	ni.region.MoveCenter = ni.region.MoveCenter.Fixed
		moveContrast	{mustBeA(moveContrast,["double","ni.reference.results.Contrast"]), mustBeScalarOrEmpty} = []
	end
		
	methods (Access = protected, Sealed)
		function center = getCenter (this)
			center = this.center;
			if this.moveCenter == ni.region.MoveCenter.Fixed || isempty(this.moveContrast)
				return;
			end
			
			map = getContrast(this.moveContrast);
			map = map.stats;
			if ~any(map.mask)
				warning('No voxel survived. Default to user-specified center.');
				return
			end
			
			switch this.moveCenter
				case ni.region.MoveCenter.GlobalMaximum
					xyz = map.cluster(1).location;
				case ni.region.MoveCenter.LocalMaximum
					xyz = cat(1, map.cluster.location);
				case ni.region.MoveCenter.NearestSuprathrehsold
					xyz = getLocation(map);
					xyz = xyz(map.mask,:);
				case ni.region.MoveCenter.NearestInMask
					xyz = getLocation(map);
			end
			
			[~,j] = min(sum((xyz - center) .^ 2, 2));
			center = xyz(j,:);
		end
	end
end