classdef VoxelList
	properties (Access = public)
		voxelList(1,:)		double {mustBeInteger, mustBePositive}
	end

	methods (Access = protected)
		function xyz = onGetLocation (this, volume)
			xyz = getLocation(volume, this.voxelList);
		end
	end
end