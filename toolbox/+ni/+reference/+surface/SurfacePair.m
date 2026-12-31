classdef SurfacePair < handle & ni.types.Surface
	properties (GetAccess = public, SetAccess = ?io.serializer)
		name(1,1)				string = string(missing)
	end

	properties (GetAccess = public, SetAccess = private)
		leftHemisphere			ni.reference.surface.Surface
		rightHemisphere			ni.reference.surface.Surface
	end

	properties (GetAccess = public, SetAccess = private, Transient, NonCopyable)
		loaded				= false
	end

	methods
		function this = SurfacePair (leftHemisphere, rightHemisphere, name, arg)
			arguments
				leftHemisphere				{mustBeA(leftHemisphere, ["char","cell","string","ni.types.Surface","ni.image.ImageFile","ni.reference.File"])} = string.empty
				rightHemisphere				{mustBeA(rightHemisphere, ["char","cell","string","ni.types.Surface","ni.image.ImageFile","ni.reference.File"])} = string.empty
				name(1,1)					string = string(missing)
				arg.numNodes(1,1)			double {mustBeInteger, mustBePositive} = 1
				arg.geometricType(1,1)		ni.space.surface.GeometricType = ni.space.surface.GeometricType.Unknown
				arg.topologicalType(1,1)	ni.space.surface.TopologicalType = ni.space.surface.TopologicalType.Unknown
			end

			this = this@ni.types.Surface(1);
			arg = namedargs2cell(arg);
			this.name = name;
			this.brainStructure = ni.types.BrainStructure.Cortex;
			if isa(leftHemisphere, 'ni.reference.surface.Surface')
				assert(leftHemisphere.brainStructure == ni.types.BrainStructure.CortexLeft, 'Structure for left hemisphere is wrong.');
				this.leftHemisphere = leftHemisphere;
			else
				this.leftHemisphere = ni.reference.surface.Surface(leftHemisphere, name, arg{:}, 'brainStructure', ni.types.BrainStructure.CortexLeft);
			end
			if isa(rightHemisphere, 'ni.reference.surface.Surface')
				assert(rightHemisphere.brainStructure == ni.types.BrainStructure.CortexRight, 'Structure for right hemisphere is wrong.');
				this.rightHemisphere = rightHemisphere;
			else
				this.rightHemisphere = ni.reference.surface.Surface(rightHemisphere, name, arg{:}, 'brainStructure', ni.types.BrainStructure.CortexRight);
			end
			this.numNodes = this.leftHemisphere.numNodes;
			this.geometricType = this.leftHemisphere.geometricType;
			this.topologicalType = this.leftHemisphere.topologicalType;
			this.loaded = this.leftHemisphere.loaded && this.rightHemisphere.loaded;
		end

		function disp (this)
			if numel(this) > 1
				Name = [this.name]';
				GeometricType = [this.geometricType]';
				TopologicalType = [this.topologicalType]';
				disp(table(Name, GeometricType, TopologicalType));
			else
				builtin('disp', this);
			end
		end
	end

	methods (Access = protected)
		function mesh = onGetSurface (this)
			mesh = [getSurface(this.leftHemisphere), getSurface(this.rightHemisphere)];
			this.numNodes = mesh(1).numNodes;
			this.geometricType = mesh(1).geometricType;
			this.topologicalType = mesh(1).topologicalType;
			this.loaded = true;
		end

		function onFlush (this)
			flush(this.leftHemisphere);
			flush(this.rightHemisphere);
			this.loaded = this.leftHemisphere.loaded && this.rightHemisphere.loaded;
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.CapitalizeXmlNodeNames = true;
	classInfo.Property("name").SerializationMode = "attribute";
	addProperty(classInfo, "leftHemisphere", ClassName="ni.reference.File", Encoder=@encodeLeftHemisphere);
	addProperty(classInfo, "rightHemisphere", ClassName="ni.reference.File", Encoder=@encodeRightHemisphere);
	classInfo.AfterDecoding = @afterDecoding;
end

function [this, value] = encodeLeftHemisphere (this, ~, ~)
	value = [this.leftHemisphere.file];
end

function [this, value] = encodeRightHemisphere (this, ~, ~)
	value = [this.rightHemisphere.file];
end

function this = afterDecoding (this, decoder)
	this.leftHemisphere = ni.reference.surface.Surface(decoder.Properties.leftHemisphere, this.name, ...
		'brainStructure',	ni.types.BrainStructure.CortexLeft, ...
		'numNodes',			this.numNodes, ...
		'geometricType',	this.geometricType, ...
		'topologicalType',	this.topologicalType);
	this.rightHemisphere = ni.reference.surface.Surface(decoder.Properties.rightHemisphere, this.name, ...
		'brainStructure',	ni.types.BrainStructure.CortexRight, ...
		'numNodes',			this.numNodes, ...
		'geometricType',	this.geometricType, ...
		'topologicalType',	this.topologicalType);
end