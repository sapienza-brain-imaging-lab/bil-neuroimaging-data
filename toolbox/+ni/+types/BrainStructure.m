classdef BrainStructure
	properties (GetAccess = public, SetAccess = immutable)
		structure
		hemisphere
	end
	
	properties (GetAccess = private, SetAccess = immutable)
		code
	end
	
	methods
		function this = BrainStructure (code)
			this.code = code;
			this.structure = ni.types.Structure(mod(code, 100));
			this.hemisphere = ni.types.Hemisphere(floor(code ./ 100));
		end
	end
	
	enumeration
		Unknown						(  0)
		AccumbensLeft				(101)
		AccumbensRight				(201)
		Accumbens					(301)
		AllWhiteMatter				(302)
		AllGreyMatter				(303)
		AmygdalaLeft				(104)
		AmygdalaRight				(204)
		Amygdala					(304)
		BrainStem					(305)
		CaudateLeft					(106)
		CaudateRight				(206)
		Caudate						(306)
		CerebellarWhiteMatterLeft	(107)
		CerebellarWhiteMatterRight	(207)
		CerebellarWhiteMatter		(307)
		CerebellumLeft				(108)
		CerebellumRight				(208)
		Cerebellum					(308)
		CerebralWhiteMatterLeft		(109)
		CerebralWhiteMatterRight	(209)
		CerebralWhiteMatter			(309)
		CortexLeft					(110)
		CortexRight					(210)
		Cortex						(310)
		CortexRightAndLeft			(310)
		DiencephalonVentralLeft		(111)
		DiencephalonVentralRight	(211)
		DiencephalonVentral			(311)
		HippocampusLeft				(112)
		HippocampusRight			(212)
		Hippocampus					(312)
		Other						( 13)
		OtherGreyMatter				( 14)
		OtherWhiteMatter			( 15)
		PallidumLeft				(116)
		PallidumRight				(216)
		Pallidum					(316)
		PutamenLeft					(117)
		PutamenRight				(217)
		Putamen						(317)
		ThalamusLeft				(118)
		ThalamusRight				(218)
		Thalamus					(318)
		Head						(319)
	end
	
	methods (Static)
		function structure = get (str, str2)
			if ~nargin || isempty(str)
				structure = ni.types.BrainStructure.Other;
			elseif nargin == 1
				if ischar(str) || iscellstr(str) || isstring(str)
					structure = ni.types.BrainStructure(str);
				elseif isa(str, 'ni.types.BrainStructure')
					structure = str;
				else
					warning('Invalid brain structure specification.');
					structure = ni.types.BrainStructure.Unknown;
				end
			else
				structure = ni.types.Structure.get(str);
				hemisphere = ni.types.Hemisphere.get(str2);
				if any(hemisphere == [ni.types.Hemisphere.Left, ni.types.Hemisphere.Right])
					structure = ni.types.BrainStructure(string(structure) + string(hemisphere));
				else
					structure = ni.types.BrainStructure(string(structure));
				end
			end
		end
	end
	
	methods
		function val = double (this)
			val = reshape([this.code], size(this));
		end
		
		function [a,b,c] = unique (this)
			[~,b,c] = unique(double(this));
			a = this(b);
		end
		
		function flag = eq (this, that)
			flag = double(this) == double(that);
		end
	end
end
