classdef TemporalUnits
	properties
		code
		multiplier
	end
	
	enumeration
		Unknown				(0, 1)
		Seconds				(8, 1)
		Milliseconds		(16, 1e-3)
		Microseconds		(24, 1e-6)
		Hertz				(32, 1)
		PartsPerMillion		(40, 1)
		RadiansPerSecond	(48, 1)
	end
	
	properties (Access = private, Constant)
		name = {'Unknown', 'Seconds', 'Milliseconds', 'Microseconds', 'Hertz', 'PartsPerMillion', 'RadiansPerSecond'}
		num  = [0 8 16 24 32 40 48]
	end
	
	methods
		function this = TemporalUnits (code, multiplier)
			this.code = code;
			this.multiplier = multiplier;
		end
		
		function code = double (this)
			code = [this.code];
		end
		
		function value = toSeconds (this, value)
			value = value .* [this.multiplier];
		end
	end

	methods (Static)
		function units = get (arg)
			if ~nargin || isempty(arg)
				units = ni.image.nifti.TemporalUnits.Unknown;
			elseif ischar(arg) || iscellstr(arg) || isstring(arg)
				units = ni.image.nifti.TemporalUnits(arg);
			elseif isa(arg, 'ni.image.nifti.TemporalUnits')
				units = arg;
			elseif isnumeric(arg)
				units = repmat(ni.image.nifti.TemporalUnits.Unknown, size(arg));
				[ex,j] = ismember(arg, ni.image.nifti.TemporalUnits.num);
				units(ex) = ni.image.nifti.TemporalUnits(ni.image.nifti.TemporalUnits.name(j(ex)));
			else
				warning('Invalid temporal unit specification.');
				units = ni.image.nifti.TemporalUnits.Unknown;
			end
		end
	end

end
