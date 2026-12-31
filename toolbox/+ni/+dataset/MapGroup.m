classdef (Sealed) MapGroup < ni.types.internal.LinkedObject
	properties (GetAccess = public, SetAccess = private)
		dataset
		map						ni.dataset.Map
	end
	
	properties (GetAccess = ?ni.dataset.Map, SetAccess = private)
		structure
		structureName
		isSurface
		hasPositions
		space
		dim
		mask
		data
		datasetIndex
		mapIndex
	end
	
	methods (Access = ?ni.dataset.Dataset)
		function this = MapGroup (dataset, row, structure, datasetIndex)
			this				= this@ni.types.internal.LinkedObject(dataset);
			this.dataset		= dataset;
			this.structure		= structure;
			this.structureName	= cellfun(@(x)join(string([x.brainStructure]), " + "), structure);
			this.isSurface		= false(size(structure));
			this.hasPositions	= true(size(structure));
			this.space			= cell(size(structure));
			this.dim			= this.space;
			this.mask			= this.space;
			this.data			= this.space;
			this.datasetIndex	= datasetIndex;
			this.mapIndex		= this.space;

			rowName				= getRowNames(this.dataset);
			rowName				= num2cell(rowName(row));
			row					= num2cell(row);			
			for i=1:length(this.structure)
				this.map(:,i)	= createMaps(this, row, rowName, structure{i}, i);
			end
			listen(this, 'DataChanged', @this.onDataChanged);
		end
	end
	
	methods (Access = private)
		function M = createMaps (this, row, rowName, structure, index)
			vol = isVolume(structure);
			if all(vol)
				this.isSurface(index)		= false;
				[this.space{index}, this.mapIndex{index}, this.dim{index}] = ...
					volumeMap(this, structure);
			elseif ~any(vol)
				this.isSurface(index)		= true;
				[this.space{index}, this.mapIndex{index}, this.dim{index}] = ...
					surfaceMap(this, structure);
				this.hasPositions(index)	= isa(this.space{index}, "ni.space.surface.Mesh");
			else
				% Mix of volume and surface
				this.isSurface(index)		= true;
				[surfSpace, surfIndex, surfDim] = ...
					surfaceMap(this, structure(~vol));
				this.hasPositions(index)	= isa(surfSpace, "ni.space.surface.Mesh");
				volSpace				= volumeMap(this, structure(vol));
				volIndex				= (1:volSpace.numNodes) + surfDim(1);
				this.space{index}		= join([surfSpace, volSpace]);
				this.mapIndex{index}	= [surfIndex, volIndex];
				this.dim{index}			= [surfDim(1) + volSpace.numNodes, 1];
			end
			
			this.mask{index}			= false(this.dim{index});
			if isinteger(this.dataset.data.dataType)
				this.data{index}		= zeros(this.dim{index}, this.dataset.data.dataType.type);
			else
				this.data{index}		= NaN(this.dim{index}, this.dataset.data.dataType.type);
			end
			
			M(length(row),1)	= ni.dataset.Map;
			[M.dataset]			= deal(this.dataset);
			[M.group]			= deal(this);
			[M.structureIndex]	= deal(index);
			[M.row]				= row{:};
			[M.name]			= rowName{:};
		end
		
		function [space, index, dim] = surfaceMap (~, structure)
			if isscalar(structure)
				space		= surfaceOrTopology(structure);
				index		= structure.nodeList;
			else
				mesh		= arrayfun(@surfaceOrTopology, structure);
				numElements	= [0, cumsum([mesh.numNodes])];
				index		= arrayfun(@(x,y)x{1}+y, {structure.nodeList}, numElements(1:end-1), 'UniformOutput', false);
				space		= join(mesh);
				index		= [index{:}];
			end
			if isempty(space)
				error('Cannot create map: no surface associated to this dataset.');
			end
			dim				= [space.numNodes, 1];
		end
		
		function [space, index, dim] = volumeMap (this, structure)
			if isequal(structure.voxelList, 1:prod(this.dataset.space.volume.numVoxels))
				space	= this.dataset.space.volume;
				index	= structure.voxelList;
			else
				space	= subvolume(this.dataset.space.volume, [structure.voxelList]);
				index	= space.voxelList;
			end
			dim = space.numVoxels;
		end
	end
	
	methods
		function delete (this)
			delete(this.map);
		end

		function [varargout] = erode (this, mask)
			% ERODE    Erode the map mask
			
			arguments
				this(1,1)		ni.dataset.MapGroup
				mask(1,:)		logical = []
			end
			
			if isempty(mask)
				mask = this.dataset.mask;
			else
				assert(isequal(size(mask), size(this.dataset.mask)), 'Matrix dimensions must agree.');
			end
			
			for i=1:length(this.space)
				mask(this.datasetIndex{i}) = erode(this.space{i}, mask(this.datasetIndex{i}));
			end

			if nargout
				varargout = {mask};
			else
				this.mask = mask;
			end
		end

		function [varargout] = dilate (this, mask)
			% DILATE    Erode the map mask
			
			arguments
				this(1,1)		ni.dataset.MapGroup
				mask(1,:)		logical = []
			end
			
			if isempty(mask)
				mask = this.dataset.mask;
			else
				assert(isequal(size(mask), size(this.dataset.mask)), 'Matrix dimensions must agree.');
			end
			
			for i=1:length(this.space)
				mask(this.datasetIndex{i}) = dilate(this.space{i}, mask(this.datasetIndex{i}));
			end

			if nargout
				varargout = {mask};
			else
				this.mask = mask;
			end
		end

		function [varargout] = smooth (this, fwhm, arg)
			%SMOOTH Smooth map
			% DAT = SMOOTH(MAP, FWHM) smooths a map with a 3D Gaussian
			% filter with a full-width-at-half maximum of FWHM millimeters,
			% and returns the smoothed data.
			%
			% SMOOTH(MAP, FWHM) smooths the map in-place.

			arguments
				this(1,1)		ni.dataset.MapGroup
				fwhm(1,1)		double {mustBeReal, mustBePositive, mustBeFinite}
				arg.precomputedDistances(1,:)	ni.space.surface.GeodesicDistances = ni.space.surface.GeodesicDistances.empty
				arg.scaleByNodeArea(1,1)		logical = true
			end
			
			inPlace = nargout == 0;
			if ~inPlace
				if nargout < 1
					error("Too few output arguments.");
				elseif nargout > 1
					error("Too many output arguments.");
				end
			end
			arg = namedargs2cell(arg);
			checkPositions(this);
			
			dat = this.dataset.data(:,:);
			mask = this.dataset.mask;
			for i=1:length(this.space)
				mdat = NaN(size(dat,1), prod(this.dim{i}));
				inside = mask(this.datasetIndex{i});
				mdat(:, this.mapIndex{i}(inside)) = dat(:, this.datasetIndex{i}(inside));
				mdat = smooth(this.space{i}, mdat, fwhm, arg{:});
				dat(:, this.datasetIndex{i}) = mdat(:, this.mapIndex{i});
			end
			
			if inPlace
				this.dataset.data(:,:) = dat;
			else
				varargout = {dat};
			end
		end
	end
	
	methods (Access = ?ni.dataset.Map)
		function checkPositions (this, index)
			% Distances cannot be computed from the triangles alone
			arguments
				this(1,1)	ni.dataset.MapGroup
				index		double = 1:length(this.hasPositions)
			end

			if ~all(this.hasPositions(index))
				error('ni:noSurface', 'Cannot smooth: no surface associated to this dataset.');
			end
		end
	end

	methods (Access = private)
		function onDataChanged (this, ~, ~)
			mapChanged(this.map);
		end
	end
end

function mesh = surfaceOrTopology (structure)
	% The triangles of standard meshes are known even without a surface
	mesh = findSurface(structure);
	if isempty(mesh)
		mesh = standardTopology(structure.density, structure.brainStructure);
	end
end

function rowName = getRowNames (dataset)
	if isTimeSeries(dataset)
		rowName = "t = " + string((0:(dataset.rows.numPoints-1)) * dataset.rows.step + dataset.rows.start)' + "s";
	else
		rowName = [dataset.rows.map.name]';
	end
end
