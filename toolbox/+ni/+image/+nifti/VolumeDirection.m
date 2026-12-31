classdef VolumeDirection < double
	enumeration
		Unknown   (0)
		Frequency (1)
		Phase     (2)
		Slice     (3)
	end

	methods (Static)
		function type = get (str)
			if ~nargin || isempty(str)
				type = ni.image.nifti.VolumeDirection.Unknown;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				type = ni.image.nifti.VolumeDirection(str);
			elseif isa(str, 'ni.image.nifti.VolumeDirection')
				type = str;
			else
				warning('Invalid volume dimension type.');
				type = ni.image.nifti.VolumeDirection.Unknown;
			end
		end
	end
end
