classdef Spatial < ni.types.dimensions.Dimension
	properties (Access = public)
		volume(1,1)		ni.space.volume.Volume = ni.space.volume.Volume([64 64 30])
	end
	
	methods (Access = public, Sealed)
		function [varargout] = getLocation (this, structure)
			arguments
				this(1,:)		ni.types.dimensions.Spatial
				structure(1,:)	{mustBeA(structure,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
			end
			
			varargout = cell(size(this));
			for i=1:length(this)
				idx	= filterStructures(this(i), structure);
				varargout{i} = onGetLocation(this(i), idx);
			end
		end
		
		function [d, index] = nearestIndex (this, xyz)
			arguments
				this(1,:)		ni.types.dimensions.Spatial
				xyz(:,3)		double {mustBeReal, mustBeFinite}
			end

			m = length(this);
			n = size(xyz,1);
			d = zeros(m,n);
			index = d;
			for i=1:m
				loc = onGetLocation(this(i), true(size(this(i).structure)));
				for j=1:n
					[d(i,j), index(i,j)] = min(vecnorm(xyz(j,:) - loc, 2, 2));
				end
			end
		end
		
		function [varargout] = getGeometries (this)
			arguments
				this(1,:)		ni.types.dimensions.Spatial
			end
			
			varargout = cell(size(this));
			for i=1:length(this)
				varargout{i} = onGetGeometry(this(i));
			end
		end
		
		function [varargout] = getGeometry (this)
			arguments
				this(1,:)		ni.types.dimensions.Spatial
			end
			
			varargout = cell(size(this));
			for i=1:length(this)
				varargout{i} = join(onGetGeometry(this(i)));
			end
		end
		
		function mask = structureMask (this, structure)
			arguments
				this(1,1)			ni.types.dimensions.Spatial
				structure(1,:)		{mustBeA(structure,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
			end
			
			mask = false(1, this.dim);
			try %#ok<TRYNC>
				[~, idx] = findStructure(this, structure);
				mask([idx{:}]) = true;
			end
		end
		
		function idx = indices (this, structure, arg)
			arguments
				this(1,1)			ni.types.dimensions.Spatial
				structure(1,:)		{mustBeA(structure,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
				arg.Collapse(1,1)	logical = true
			end
			
			[~, idx] = findStructure(this, structure);
			if arg.Collapse
				idx = [idx{:}];
			end
		end
	end
	
	methods (Access = ?ni.dataset.Dataset, Sealed)
		function [structure, datasetIdx] = findStructure (this, structure)
			idx			= find(filterStructures(this, structure));
			if isParcel(this)
				elements = this.parcel;
			else
				elements = this.structure;
			end
			structure	= elements(idx);
			dims		= [elements.dim];
			endIndex	= cumsum(dims);
			startIndex	= [1, endIndex+1];
			datasetIdx	= arrayfun(@(i)startIndex(i):endIndex(i), idx, 'UniformOutput', false);
		end
	end
	
	methods (Access = protected, Abstract)
		xyz = onGetLocation (this, index)
		geo = onGetGeometry (this)
		structure = filterStructures (this, structure)
	end
end
