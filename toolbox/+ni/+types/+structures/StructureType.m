classdef StructureType < double
	enumeration
		Parcel			(5)
		VoxelSet		(3)
		NodeSet			(4)
	end

	methods (Static)
		function dimension = get (str)
			if ~nargin || isempty(str)
				dimension = ni.types.structures.StructureType.Parcel;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				dimension = ni.types.structures.StructureType(str);
			elseif isa(str, 'ni.types.structures.StructureType')
				dimension = str;
			else
				warning('Invalid structure type specification: defaulting to parcel.');
				dimension = ni.types.structures.StructureType.Parcel;
			end
		end
	end

end
