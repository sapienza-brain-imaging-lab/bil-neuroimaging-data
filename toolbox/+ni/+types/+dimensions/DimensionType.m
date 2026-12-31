classdef DimensionType < double
	enumeration
		Unknown			(0)
		Series			(1)
		Maps			(2)
		Labels			(3)
		BrainModel		(4)
		Parcels			(5)
	end

	methods (Static)
		function dimension = get (str)
			if ~nargin || isempty(str)
				dimension = ni.types.dimensions.DimensionType.Labels;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				dimension = ni.types.dimensions.DimensionType(str);
			elseif isa(str, 'ni.types.dimensions.DimensionType')
				dimension = str;
			else
				warning('Invalid dimension type specification: defaulting to labels.');
				dimension = ni.types.dimensions.DimensionType.Labels;
			end
		end
	end
end
