classdef (Abstract) Dataset < handle & matlab.mixin.Heterogeneous
	properties (GetAccess = public, SetAccess = immutable)
		type(1,1)			ni.types.DatasetType = ni.types.DatasetType.Map
	end

	properties (GetAccess = public, SetAccess = public, Dependent)
		surfaceSet(1,1)		ni.reference.surface.SurfaceSet
		renderOptions(1,1)	ni.render.options.RenderOptions
	end

	properties (Access = private)
		prSurfaceSet
		prRenderOptions
	end

	events (ListenAccess = public, NotifyAccess = protected)
		DataChanged
		RenderOptionsChanged
	end

	methods (Static, Sealed, Access=protected)
		function default_object = getDefaultScalarElement
			default_object = ni.reference.dataset.Map;
		end
	end

	methods (Access = protected)
		function this = Dataset (type)
			this.type = type;
			this.prSurfaceSet = ni.reference.surface.SurfaceSet;
			if type == ni.types.DatasetType.Label
				this.prRenderOptions = ni.render.options.LabelRenderOptions;
			else
				this.prRenderOptions = ni.render.options.MapRenderOptions;
			end
		end
	end

	methods
		function surfaceSet = get.surfaceSet (this)
			surfaceSet = this.prSurfaceSet;
		end

		function set.surfaceSet (this, surfaceSet)
			this.prSurfaceSet = surfaceSet;
			onSetSurfaceSet(this, surfaceSet);
		end

		function options = get.renderOptions (this)
			options = this.prRenderOptions;
		end

		function set.renderOptions (this, options)
			if this.type == ni.types.DatasetType.Label
				mustBeA(options, "ni.render.options.LabelRenderOptions");
			else
				mustBeA(options, "ni.render.options.MapRenderOptions");
			end
			this = onSetRenderOptions(this, options);
			notify(this, 'RenderOptionsChanged');
		end
	end

	methods (Access = public, Sealed)
		function this = getDataset (this)
			if isempty(this)
				this = ni.dataset.Dataset.empty;
				return;
			end
			for i=1:numel(this)
				this(i) = onGetDataset(this(i));
			end
		end

		function this = getReference (this)
			if isempty(this)
				this = ni.reference.dataset.Map.empty;
				return;
			end
			for i=1:numel(this)
				this(i) = onGetReference(this(i));
			end
		end

		function flag = isMap (this)
			flag = reshape([this.type] == ni.types.DatasetType.Map, size(this));
		end

		function flag = isLabel (this)
			flag = reshape([this.type] == ni.types.DatasetType.Label, size(this));
		end

		function flag = isTimeSeries (this)
			flag = reshape([this.type] == ni.types.DatasetType.TimeSeries, size(this));
		end

		function flag = hasBrainModel (this)
			flag = false(size(this));
			for i=1:numel(this)
				flag(i) = onHasBrainModel(this(i));
			end
		end

		function flag = hasVolumes (this)
			flag = false(size(this));
			for i=1:numel(this)
				flag(i) = onHasVolumes(this(i));
			end
		end

		function flag = hasSurfaces (this)
			flag = false(size(this));
			for i=1:numel(this)
				flag(i) = onHasSurfaces(this(i));
			end
		end

		function flag = hasParcels (this)
			flag = false(size(this));
			for i=1:numel(this)
				flag(i) = onHasParcels(this(i));
			end
		end

		function flush (this)
			for i=1:numel(this)
				onFlush(this(i));
			end
		end

		function addSurface (this, surface)
			arguments
				this(1,:)			ni.types.Dataset
				surface(1,:)		ni.types.Surface
			end

			if ~isempty(this)
				add([this.prSurfaceSet], surface);
			end
		end

		function S = findSurface (this, varargin)
			S = findSurface([this.prSurfaceSet], varargin{:});
		end

		function R = render (this, space, arg)
			arguments
				this(1,:)				ni.types.Dataset
				space					{mustBeA(space, ["ni.space.volume.Slice", "ni.space.surface.Mesh"]), mustBeScalarOrEmpty} = ni.space.volume.Slice.empty
				arg.overlay(1,:)		{mustBeA(arg.overlay,["char","cell","string","ni.types.Dataset"])} = ni.reference.dataset.Map.empty
				arg.region
				arg.globalAlpha(1,1)	double {mustBeReal, mustBeGreaterThanOrEqual(arg.globalAlpha,0), mustBeLessThanOrEqual(arg.globalAlpha,1)}
				arg.additiveAlpha(1,1)	double {mustBeReal, mustBeGreaterThanOrEqual(arg.additiveAlpha,0), mustBeLessThanOrEqual(arg.additiveAlpha,1)}
				arg.defaultColor(1,4)	double {mustBeReal, mustBeGreaterThanOrEqual(arg.defaultColor,0), mustBeLessThanOrEqual(arg.defaultColor,1)}
			end

			ni.internal.require("ni.render.Rendering", "BIL Neuroimaging UI Toolbox");
			arg = namedargs2cell(arg);
			R = ni.render.Rendering(this, space, arg{:});
		end

		function A = show (this, parent, space, rarg, arg)
			arguments
				this(1,1)				ni.types.Dataset
				parent					{mustBeA(parent, ["matlab.ui.container.Container", "ni.render.RenderingAxes"]), mustBeScalarOrEmpty} = matlab.ui.container.Container.empty
				space					{mustBeA(space, ["ni.space.volume.Slice", "ni.space.surface.Mesh"]), mustBeScalarOrEmpty} = ni.space.volume.Slice.empty
				rarg.overlay(1,:)		{mustBeA(rarg.overlay,["char","cell","string","ni.types.Dataset"])}
				rarg.region
				rarg.globalAlpha(1,1)	double {mustBeReal, mustBeGreaterThanOrEqual(rarg.globalAlpha,0), mustBeLessThanOrEqual(rarg.globalAlpha,1)}
				rarg.additiveAlpha(1,1)	double {mustBeReal, mustBeGreaterThanOrEqual(rarg.additiveAlpha,0), mustBeLessThanOrEqual(rarg.additiveAlpha,1)}
				rarg.defaultColor(1,4)	double {mustBeReal, mustBeGreaterThanOrEqual(rarg.defaultColor,0), mustBeLessThanOrEqual(rarg.defaultColor,1)}
				arg.interactions		string = string.empty
			end

			ni.internal.require("ni.render.Rendering", "BIL Neuroimaging UI Toolbox");
			rarg = namedargs2cell(rarg);
			R = ni.render.Rendering(this, space, rarg{:});
			A = show(R, parent, interactions=arg.interactions);
		end

		function B = browse (this, arg)
			arguments
				this(1,:)			ni.types.Dataset
				arg.overlay(1,:)	{mustBeA(arg.overlay,["char","cell","string","ni.types.Dataset"])}
				arg.region(1,:)		{mustBeA(arg.region,["ni.region.Region","ni.region.RegionDefinition"])}
			end

			ni.internal.require("ni.ui.BrowserWindow", "BIL Neuroimaging UI Toolbox");
			if isempty(this)
				B = ni.ui.component.Browser.empty;
				return;
			end

			this = getReference(this);
			name = this(1).name;
			collection = ni.reference.Collection(name);
			add(collection, this);
			if isfield(arg, 'overlay')
				add(collection, arg.overlay, 'overlay', true);
			end

			B = browse(collection, 'Title', "Browse dataset " + name);
			if isfield(arg, 'overlay')
				B.BrowserContext.Overlay = collection.overlay;
			end
			if isfield(arg, 'region')
				B.BrowserContext.Region = arg.region;
			end
		end

		function [rgb, range] = colorbar (this)
			arguments
				this(1,1)	ni.types.Dataset
			end

			[rgb, range] = colorbar(this.prRenderOptions, this);
		end
	end

	methods (Access = protected)
		function this = onSetSurfaceSet (this, ~)
		end

		function this = onSetRenderOptions (this, options)
			this.prRenderOptions = options;
		end

		function this = onGetDataset (this)
		end

		function this = onGetReference (this)
		end

		function onAddSurface (~, ~)
		end

		function onFlush (~)
		end

		function flag = onHasBrainModel (~)
			flag = false;
		end

		function flag = onHasVolumes (~)
			flag = false;
		end

		function flag = onHasSurfaces (~)
			flag = false;
		end

		function flag = onHasParcels (~)
			flag = false;
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.Property("surfaceSet").Enabled = false;
	classInfo.Property("renderOptions").Optional = true;
end