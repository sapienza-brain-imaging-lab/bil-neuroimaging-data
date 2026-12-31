classdef SpatialUnits
	properties
		code
		multiplier
	end
	
	enumeration
		Unknown			(0, 1)
		Meters			(1, 1000)
		Millimeters		(2, 1)
		Micron			(3, 1e-3)
	end
	
	properties (Access = private, Constant)
		name = {'Unknown', 'Meters', 'Millimeters', 'Micron'}
		num  = [0 1 2 3]
	end
	
	methods
		function this = SpatialUnits (code, multiplier)
			this.code = code;
			this.multiplier = multiplier;
		end
		
		function code = double (this)
			code = [this.code];
		end
		
		function value = toMillimeters (this, value)
			value = value .* [this.multiplier];
		end
	end
	
	methods (Static)
		function units = get (arg)
			if ~nargin || isempty(arg)
				units = ni.image.nifti.SpatialUnits.Unknown;
			elseif ischar(arg) || iscellstr(arg) || isstring(arg)
				units = ni.image.nifti.SpatialUnits(arg);
			elseif isa(arg, 'ni.image.nifti.SpatialUnits')
				units = arg;
			elseif isnumeric(arg)
				units = repmat(ni.image.nifti.SpatialUnits.Unknown, size(arg));
				[ex,j] = ismember(arg, ni.image.nifti.SpatialUnits.num);
				units(ex) = ni.image.nifti.SpatialUnits(ni.image.nifti.SpatialUnits.name(j(ex)));
			else
				warning('Invalid spatial unit specification.');
				units = ni.image.nifti.SpatialUnits.Unknown;
			end
		end
	end

end
