classdef SliceOrder < double
	enumeration
		Unknown                (0)
		Ascending              (1)
		SequentialIncreasing   (1)
		Descending             (2)
		SequentialDecreasing   (2)
		Interleaved            (3)
		AlternatingIncreasing  (3)
		AlternatingDecreasing  (4)
		AlternatingIncreasing2 (5)
		AlternatingDecreasing2 (6)
		
	end

	methods (Static)
		function order = get (str)
			if ~nargin || isempty(str)
				order = ni.image.nifti.SliceOrder.Unknown;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				order = ni.image.nifti.SliceOrder(str);
			elseif isa(str, 'ni.image.nifti.SliceOrder')
				order = str;
			else
				warning('Invalid slice order specification.');
				order = ni.image.nifti.SliceOrder.Unknown;
			end
		end
	end

end
