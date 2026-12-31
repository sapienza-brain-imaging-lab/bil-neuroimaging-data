classdef (HandleCompatible) Surface < ni.space.Geometry & mixin.serializable
	properties (GetAccess = public, SetAccess = private, Dependent)
		density(1,1)			ni.space.surface.MeshDensity
	end

	properties (Access = public)
		brainStructure(1,1)		ni.types.BrainStructure {mustBeMember(brainStructure, ["Cortex","CortexRightAndLeft","CortexLeft","CortexRight","Cerebellum","CerebellumLeft","CerebellumRight"])} = "Cortex"
		geometricType(1,1)		ni.space.surface.GeometricType = ni.space.surface.GeometricType.Unknown
		topologicalType(1,1)	ni.space.surface.TopologicalType = ni.space.surface.TopologicalType.Unknown
	end

	methods
		function this = Surface (numNodes)
			arguments
				numNodes(1,1)
			end

			if isa(numNodes, 'ni.types.Surface')
				numNodes = numNodes.numNodes;
			elseif isa(numNodes, 'ni.space.surface.MeshDensity')
				numNodes = double(numNodes);
			elseif ~isnumeric(numNodes)
				numNodes = double(ni.space.surface.MeshDensity(numNodes));
			end
			this = this@ni.space.Geometry(numNodes);
		end

		function density = get.density (this)
			if this.numNodes == 0
				density = ni.space.surface.MeshDensity.Unknown;
			elseif any(this.numNodes == double(ni.space.surface.MeshDensity.standard))
				density = ni.space.surface.MeshDensity.get(this.numNodes);
			else
				density = ni.space.surface.MeshDensity.Custom;
			end
		end
	end

	methods (Access = public, Sealed)
		function mesh = getSurface (this)
			if isempty(this)
				mesh = ni.space.surface.Mesh.empty;
				return;
			end
			mesh = cell(size(this));
			for i=1:numel(this)
				mesh{i} = onGetSurface(this(i));
			end
			mesh = [mesh{:}];
		end

		function this = getReference (this)
			if isempty(this)
				this = ni.reference.surface.Surface.empty;
				return;
			end
			for i=1:numel(this)
				this(i) = onGetReference(this(i));
			end
		end

		function dim = brainModel (this)
			dim = repmat(ni.types.dimensions.BrainModel, size(this));
			for i=1:numel(this)
				dim(i).structure = ni.types.structures.NodeSet(this(i).numNodes);
				dim(i).structure.brainStructure = this(i).brainStructure;
				dim(i).structure.nodeList = 1:this(i).numNodes;
				dim(i).structure.surfaceSet.surface = getReference(this(i));
			end
		end

		function flush (this)
			for i=1:numel(this)
				onFlush(this(i));
			end
		end

		function str = structure (this)
			str = ni.types.structures.NodeSet.empty;
			for i=1:numel(this)
				str(i) = ni.types.structures.NodeSet(this(i).numNodes);
				str(i).brainStructure = this(i).brainStructure;
				str(i).nodeList = 1:this(i).numNodes;
				add(str(i).surfaceSet, this(i));
			end
		end
	end

	methods (Access = protected)
		function x = getComparable (this)
			x = [string([this.numNodes]);
				string([this.brainStructure]);
				string([this.geometricType]);
				string([this.topologicalType])]';
		end

		function mesh = onGetSurface (~)
			mesh = ni.space.surface.Mesh.empty;
		end

		function this = onGetReference (this) %#ok<MANU>
			error('Cannot reference this object.');
		end

		function onFlush (~)
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	%classInfo.Property("brainStructure").Optional = false;
	classInfo.Property("brainStructure").SerializationMode = "attribute";
	classInfo.Property("geometricType").SerializationMode = "attribute";
	classInfo.Property("topologicalType").SerializedName = "hasVolumes";
	addProperty(classInfo, "density", Encoder=@encodeDensity, Optional=true, SerializationMode="attribute", DefaultValue=string(missing));
	addProperty(classInfo, "numNodes", Encoder=@encodeNumNodes, Optional=true, SerializationMode="attribute", DefaultValue=0);
	classInfo.AfterDecoding = @afterDecoding;
end

function [this, value] = encodeDensity (this, ~, ~)
	if this.density == ni.space.surface.MeshDensity.Custom
		value = string(missing);
	else
		value = string(this.density);
	end
end

function [this, value] = encodeNumNodes (this, ~, ~)
	if this.density == ni.space.surface.MeshDensity.Custom
		value = 0;
	else
		value = this.numNodes;
	end
end

function this = afterDecoding (this, decoder)
	if isfield(decoder.Properties, 'numNodes')
		this.numNodes = decoder.Properties.numNodes;
	elseif isfield(decoder.Properties, 'density')
		this.numNodes = double(ni.space.surface.MeshDensity(decoder.Properties.density));
	else
		this.numNodes = 0;
	end
end