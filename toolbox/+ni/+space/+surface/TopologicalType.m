classdef TopologicalType < double
	enumeration
		Unknown	 (0)
		Closed   (1)
		Open     (2)
		Cut      (3)
	end

	methods (Static)
		function type = get (str)
			if ~nargin || isempty(str)
				type = ni.space.surface.TopologicalType.Closed;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				type = ni.space.surface.TopologicalType(str);
			elseif isa(str, 'ni.space.surface.TopologicalType')
				type = str;
			else
				warning('Invalid surface topological specification: defaulting to closed.');
				type = ni.space.surface.TopologicalType.Closed;
			end
		end
	end
end
