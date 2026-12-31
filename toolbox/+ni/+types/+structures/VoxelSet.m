classdef VoxelSet < ni.types.structures.BrainModel & ni.types.structures.VoxelList
	methods (Access = public)
		function this = VoxelSet (varargin)
			this = this@ni.types.structures.BrainModel(varargin{:});
			this.type = ni.types.structures.StructureType.VoxelSet;
		end
	end
	
	methods (Access = protected)
		function dim = computeDim (this)
			dim = length(this.voxelList);
		end
		
		function xyz = onGetLocation (this, volume)
			xyz = onGetLocation@ni.types.structures.VoxelList(this, volume);
		end
	end
end
