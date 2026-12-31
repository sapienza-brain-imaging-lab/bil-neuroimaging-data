classdef Hemisphere < double
	enumeration
		Unknown		(0)
		Both		(3)
		Left		(1)
		LH			(1)
		L			(1)
		Right		(2)
		RH			(2)
		R			(2)
	end
	
	methods (Static)
		function hemisphere = get (str)
			if ~nargin || isempty(str)
				hemisphere = ni.types.Hemisphere.Left;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				hemisphere = ni.types.Hemisphere(str);
			elseif isa(str, 'ni.types.Hemisphere')
				hemisphere = str;
			else
				warning('Invalid hemisphere specification.');
				hemisphere = ni.types.Hemisphere.Unknown;
			end
		end
	end
end
