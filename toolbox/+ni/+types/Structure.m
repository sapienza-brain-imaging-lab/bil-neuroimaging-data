classdef Structure < double
	enumeration
		Unknown					( 0)
		Accumbens				( 1)
		WhiteMatter				( 2)
		GreyMatter				( 3)
		Amygdala				( 4)
		BrainStem				( 5)
		Caudate					( 6)
		CerebellarWhiteMatter	( 7)
		Cerebellum				( 8)
		CerebralWhiteMatter		( 9)
		Cortex					(10)
		DiencephalonVentral		(11)
		Hippocampus				(12)
		Other					(13)
		OtherGreyMatter			(14)
		OtherWhiteMatter		(15)
		Pallidum				(16)
		Putamen					(17)
		Thalamus				(18)
		Head					(19)
	end

	methods (Static)
		function structure = get (str)
			if ~nargin || isempty(str)
				structure = ni.types.Structure.Other;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				structure = ni.types.Structure(str);
			elseif isa(str, 'ni.types.Structure')
				structure = str;
			else
				warning('Invalid brain structure specification.');
				structure = ni.types.Structure.Unknown;
			end
		end
	end
	
	methods
		function structure = brainStructure (this, hemisphere)
			arguments
				this(1,1)		ni.types.Structure
				hemisphere(1,1)	ni.types.Hemisphere = ni.types.Hemisphere.Unknown
			end
			
			structure = ni.types.BrainStructure.get(this, hemisphere);
		end
	end
end
