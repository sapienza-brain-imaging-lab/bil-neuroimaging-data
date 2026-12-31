classdef (Abstract) BrainModel < ni.types.structures.Structure
	methods (Access = public, Sealed)
		function flag = isVolume (this)
			flag = [this.type] == ni.types.structures.StructureType.VoxelSet;
		end
		
		function flag = isSurface (this)
			flag = [this.type] == ni.types.structures.StructureType.NodeSet;
		end
	end
end