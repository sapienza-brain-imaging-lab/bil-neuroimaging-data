classdef SeriesUnit
	enumeration
		Unknown
		Seconds
		Hertz
		Meters
		Radians
	end

	methods (Static)
		function unit = get (str)
			if ~nargin || isempty(str)
				unit = ni.types.dimensions.SeriesUnit.Unknown;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				unit = ni.types.dimensions.SeriesUnit(str);
			elseif isa(str, 'ni.types.dimensions.SeriesUnit')
				unit = str;
			else
				warning('Invalid series unit specification: defaulting to unknown.');
				unit = ni.types.dimensions.SeriesUnit.Unknown;
			end
		end
	end

end
