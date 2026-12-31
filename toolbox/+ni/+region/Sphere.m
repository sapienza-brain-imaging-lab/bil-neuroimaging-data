classdef Sphere < ni.region.internal.WithCenter
	properties (Access = public)
		radius(1,1)		double {mustBeReal, mustBeFinite, mustBePositive} = 6
	end
	
	methods (Access = protected)
		function [weight, value] = applyRegion (this, space)
			weight = false(1, space.dim);
			center = getCenter(this);
			isVol = isVolume(space.structure);
			if any(isVol)
				mapIdx	= [space.structure(isVol).voxelList];
				dsetIdx = indices(space, isVol);
				xyz		= getLocation(space.volume, mapIdx);
				weight(dsetIdx) = double(sum((xyz - center).^2, 2) <= this.radius^2);
			end
			for i=find(~isVol)
				mesh = findSurface(space.structure(i), true);
				if ~isempty(mesh)
					mapIdx	= space.structure(i).nodeList;
					dsetIdx = indices(space, i);
					nodeIdx	= nearestNeighbor(mesh, center);
					dist	= distancesWithin(mesh, this.radius, nodeIdx);
					within	= dist ~= 0;
					within(nodeIdx) = true;		% The distance of the center is also zero
					weight(dsetIdx) = double(within(mapIdx));
				end
			end
			value = double(weight);
		end
	end
end