classdef MeshDensity < double
	enumeration
		Unknown			(0)
		Custom			(1)
		fsLR164k		(163842)
		fsLR74k			(73730)
		fsLR59k			(59292)
		fsLR32k			(32492)
	end
	
	methods (Static)
		function S = standard
			S = ni.space.surface.MeshDensity([163842 73730 59292 32492]);
		end
		
		function S = get (str)
			if ~nargin || isempty(str)
				S = ni.space.surface.MeshDensity.None;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				S = ni.space.surface.MeshDensity(str);
			elseif isa(str, 'ni.space.surface.MeshDensity')
				S = str;
			elseif isnumeric(str)
				S = ni.space.surface.MeshDensity(getStandardName(str));
			else
				warning('Invalid surface topology specification.');
				S = ni.space.surface.MeshDensity.None;
			end
		end
	end
	
	methods
		function flag = isStandard (this)
			flag = double(this) ~= 1;
		end
		
		function T = standardTopology (this, brainStructure)
			arguments
				this(1,:)			ni.space.surface.MeshDensity
				brainStructure(1,1)	ni.types.BrainStructure = ni.types.BrainStructure.Unknown
			end
			
			this = this(isStandard(this));
			if isempty(this)
				T = ni.space.surface.Triangulation.empty;
				return
			end
			
			persistent standard
			if isempty(standard)
				std = ni.space.surface.MeshDensity.standard;
				for i=1:length(std)
					standard.(string(std(i))) = loadStandardTopology(std(i));
				end
			end
			
			T = arrayfun(@(x)standard.(x), unique(string(this)), 'UniformOutput', false);
			T = [T{:}];
			if brainStructure ~= ni.types.BrainStructure.Unknown
				T = T([T.brainStructure] == brainStructure);
			end
		end
	end

	methods (Access = private)
		function T = loadStandardTopology (this)
			std = string(this);
			fileName = fullfile(fileparts(mfilename('fullpath')), lower(std) + ".topo");
			T = ni.space.surface.Triangulation.load(fileName);
			T.brainStructure = ni.types.BrainStructure.CortexLeft;
			T.topologicalType = ni.space.surface.TopologicalType.Closed;
			T(2) = ni.space.surface.Triangulation(T.triangle(:,[3 2 1]));
			T(2).brainStructure = ni.types.BrainStructure.CortexRight;
			T(2).topologicalType = ni.space.surface.TopologicalType.Closed;
		end
	end
end

function val = getStandardName (val)
	num  = [164, 74, 59, 32, 163842, 73730, 59292, 32492];
	name = {'fsLR164k', 'fsLR74k', 'fsLR59k', 'fsLR32k', 'fsLR164k', 'fsLR74k', 'fsLR59k', 'fsLR32k'};
	if isnumeric(val)
		[ex,j] = ismember(val, num);
		%if ~all(ex)
		%	warning('Invalid standard surface specification.');
		%end
		val = repmat({'Custom'}, size(val));
		val(ex) = name(j(ex));
	else
		[ex,j] = ismember(string(val), name);
		if ~all(ex)
			warning('Invalid standard surface specification.');
		end
		val = ones(size(val));
		val(ex) = num(j(ex));
	end
end