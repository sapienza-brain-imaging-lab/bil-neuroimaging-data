classdef Surface < handle & ni.types.Surface
	properties (GetAccess = public, SetAccess = ?io.serializer)
		name(1,1)				string = string(missing)
		file(1,:)				ni.reference.File
	end

	properties (GetAccess = public, SetAccess = private, Transient, NonCopyable)
		loaded					= false
	end

	properties (Access = private, Transient, NonCopyable)
		contents				ni.space.surface.Mesh
	end

	methods
		function this = Surface (data, name, arg)
			arguments
				data						{mustBeA(data, ["char","cell","string","ni.space.surface.Mesh","ni.image.ImageFile","ni.reference.File"])} = string.empty
				name(1,1)					string = string(missing)
				arg.brainStructure(1,1)		ni.types.BrainStructure {mustBeMember(arg.brainStructure, ["Cortex","CortexRightAndLeft","CortexLeft","CortexRight","Cerebellum","CerebellumLeft","CerebellumRight"])} = "Cortex"
				arg.numNodes(1,1)			double {mustBeInteger, mustBePositive} = 1
				arg.geometricType(1,1)		ni.space.surface.GeometricType = ni.space.surface.GeometricType.Unknown
				arg.topologicalType(1,1)	ni.space.surface.TopologicalType = ni.space.surface.TopologicalType.Unknown
			end

			this = this@ni.types.Surface(1);
			if isa(data, 'ni.space.surface.Mesh')
				if isempty(data)
					this(:) = [];
				else
					this.contents			= data(1);
					this.loaded				= true;
					this.name				= name;
					this.brainStructure		= data(1).brainStructure;
					this.numNodes			= data(1).numNodes;
					this.geometricType		= data(1).geometricType;
					this.topologicalType	= data(1).topologicalType;
					initialize(this, data(1).source);
					if ~isscalar(data)
						arg = namedargs2cell(arg);
						for i=2:numel(data)
							this(i) = ni.reference.Surface(data(i), name, arg{:});
						end
					end
				end
				return;
			end

			this.name				= name;
			this.brainStructure		= arg.brainStructure;
			this.numNodes			= arg.numNodes;
			this.geometricType		= arg.geometricType;
			this.topologicalType	= arg.topologicalType;
			initialize(this, data);
		end

		function setReferencePath (this, referencePath)
			arguments
				this(1,:)			ni.reference.surface.Surface
				referencePath(1,1)	string
			end

			for i=1:length(this)
				setReferencePath(this(i).file, referencePath);
			end
		end

		function disp (this)
			if numel(this) > 1
				Name = [this.name]';
				Density = [this.density]';
				BrainStructure = [this.brainStructure]';
				GeometricType = [this.geometricType]';
				TopologicalType = [this.topologicalType]';
				disp(table(Name, Density, BrainStructure, GeometricType, TopologicalType));
			else
				builtin('disp', this);
			end
		end
	end

	methods (Access = private)
		function initialize (this, data)
			this.file = ni.reference.File(data);
			if ~isempty(this.file)
				if ismissing(this.name)
					[~, this.name] = fileparts(this.file(1).fileName);
				end
				if ~this.loaded && all([this.file.loaded])
					onGetSurface(this);
				end
			end
		end
	end

	methods (Access = protected)
		function mesh = onGetSurface (this)
			if ~this.loaded
				image = load(this.file);
				if isempty(image)
					error('No surface found in this file.');
				else
					this.contents = image.surface();
					if isempty(this.contents)
						error('No surface found in this file.');
					end
					this.loaded				= true;
					this.numNodes			= this.contents.numNodes;
					this.brainStructure		= this.contents.brainStructure;
					this.geometricType		= this.contents.geometricType;
					this.topologicalType	= this.contents.topologicalType;
				end
			end
			mesh = this.contents;
		end

		function this = onGetReference (this)
		end

		function onFlush (this)
			if ~isempty(this.file)
				this.contents(:) = [];
				this.loaded = false;
			end
		end

		function x = getComparable (this)
			x = [this.numNodes; double([this.brainStructure]); double([this.geometricType])]';
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.CapitalizeXmlNodeNames = true;
	classInfo.Property("name").SerializationMode = "attribute";
end
