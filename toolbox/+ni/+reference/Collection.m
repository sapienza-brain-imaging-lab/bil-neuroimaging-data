classdef Collection < ni.reference.surface.SurfaceSet & mixin.serializable
	properties (GetAccess = public, SetAccess = ?io.serializer)
		name(1,1)			string {mustBeNonzeroLengthText} = "Image Collection"
	end

	properties (Access = public, Dependent)
		map(1,:)			ni.reference.dataset.Map
		timeSeries(1,:)		ni.reference.dataset.TimeSeries
		label(1,:)			ni.reference.dataset.Label
		overlay(1,:)		ni.reference.dataset.Map
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		volume
		shape
	end

	properties (Access = private)
		prMap				ni.reference.dataset.Map
		prTimeSeries		ni.reference.dataset.TimeSeries
		prLabel				ni.reference.dataset.Label
		prOverlay			ni.reference.dataset.Map
	end

	properties (Access = private, Transient)
		mapListener			event.listener
		timeSeriesListener	event.listener
		labelListener		event.listener
		overlayListener		event.listener
	end

	events (ListenAccess = public, NotifyAccess = protected)
		CollectionModified
	end

	methods
		function this = Collection (name)
			arguments
				name(1,1)				string {mustBeNonzeroLengthText} = "Image Collection"
			end

			this.name = name;
			addlistener(this, 'SurfaceSetModified', @(~,~)notify(this, 'CollectionModified'));
		end

		function map = get.map (this)
			map = this.prMap;
		end

		function set.map (this, map)
			checkReadOnly(this);
			if ~isempty(map)
				[map.surfaceSet] = deal(this);
			end
			this.prMap = map;
			this.mapListener = event.listener(map, 'ObjectBeingDestroyed', @this.mapDeleted);
			notify(this, 'CollectionModified');
		end

		function timeSeries = get.timeSeries (this)
			timeSeries = this.prTimeSeries;
		end

		function set.timeSeries (this, timeSeries)
			checkReadOnly(this);
			if ~isempty(timeSeries)
				[timeSeries.surfaceSet] = deal(this);
			end
			this.prTimeSeries = timeSeries;
			this.mapListener = event.listener(timeSeries, 'ObjectBeingDestroyed', @this.timeSeriesDeleted);
			notify(this, 'CollectionModified');
		end

		function label = get.label (this)
			label = this.prLabel;
		end

		function set.label (this, label)
			checkReadOnly(this);
			if ~isempty(label)
				[label.surfaceSet] = deal(this);
			end
			this.prLabel = label;
			this.mapListener = event.listener(label, 'ObjectBeingDestroyed', @this.labelDeleted);
			notify(this, 'CollectionModified');
		end

		function overlay = get.overlay (this)
			overlay = this.prOverlay;
		end

		function set.overlay (this, overlay)
			checkReadOnly(this);
			if ~isempty(overlay)
				[overlay.surfaceSet] = deal(this);
			end
			this.prOverlay = overlay;
			this.mapListener = event.listener(overlay, 'ObjectBeingDestroyed', @this.overlayDeleted);
			notify(this, 'CollectionModified');
		end

		function volume = get.volume (this)
			volume = [this.prMap, this.timeSeries];
			if ~isempty(volume)
				volume = volume(hasVolumes(volume));
			end
		end

		function shape = get.shape (this)
			shape = this.prMap;
			if ~isempty(shape)
				shape = shape(hasSurfaces(shape));
			end
		end
	end

	methods (Access = public, Sealed)
		function save (this, fileName)
			arguments
				this(1,1)		ni.reference.Collection
				fileName(1,1)	string
			end

			xmlencode(this, fileName, RootName="ImageCollection");
		end

		function v = eq (this, that)
			v = eq@handle(this, that);
		end

		function v = ne (this, that)
			v = ne@handle(this, that);
		end

		function flush (this)
			for i=1:numel(this)
				flush(this(i).surface);
				flush(this(i).map);
				flush(this(i).label);
				flush(this(i).timeSeries);
				flush(this(i).overlay);
			end
		end

		function volume = availableVolumes (this)
			arguments
				this(1,1)	ni.reference.Collection
			end

			volume = string([this.volume.name]);
		end

		function volume = availableShapes (this)
			arguments
				this(1,1)	ni.reference.Collection
			end

			volume = string([this.shape.name]);
		end

		function label = availableLabels (this)
			arguments
				this(1,1)	ni.reference.Collection
			end

			label = string([this.label.name]);
		end

		function overlay = availableOverlays (this)
			arguments
				this(1,1)	ni.reference.Collection
			end

			overlay = string([this.overlay.name]);
		end

		function volume = findVolume (this, name, default)
			arguments
				this			ni.reference.Collection {mustBeScalarOrEmpty}
				name(1,:)		string
				default(1,1)	logical = false
			end

			volume = ni.reference.dataset.Map.empty;
			if ~isempty(this) && (~isempty(name) || default)
				volume = [this.map, this.timeSeries];
				if ~isempty(volume)
					volume = volume(hasVolumes(volume));
					if ~isempty(volume)
						j = find(ismember([volume.name], name), 1);
						if isempty(j) && default
							j = 1;
						end
						volume = volume(j);
					end
				end
			end
		end

		function shape = findShape (this, name, default)
			arguments
				this(1,:)		ni.reference.Collection
				name(1,1)		string
				default(1,1)	logical = false
			end

			shape = ni.reference.dataset.Map.empty;
			for i=1:length(this)
				shape = this(i).map(hasSurfaces(this(i).map));
				if ~isempty(shape)
					if strlength(name) == 0
						shape = shape(1);
					else
						j = [shape.name] == name;
						if any(j)
							shape = shape(find(j,1));
						elseif default
							shape = shape(1);
						end
					end
				end
				if ~isempty(shape)
					return;
				end
			end
		end

		function overlay = findOverlay (this, name)
			arguments
				this			ni.reference.Collection {mustBeScalarOrEmpty}
				name(1,:)		string
			end

			overlay = ni.reference.dataset.Map.empty;
			if ~isempty(this)
				overlay = [this.overlay, this.label];
				if ~isempty(overlay)
					[ex,j] = ismember(name, [overlay.name]);
					overlay = overlay(j(ex));
				end
			end
		end

		function S = set (this)
			S = ni.reference.CollectionSet(this);
		end

		function B = show (this, parent, arg)
			arguments
				this(1,:)		ni.reference.Collection
				parent			matlab.ui.container.Container {mustBeScalarOrEmpty} = matlab.ui.container.Container.empty
				arg.Mode(1,1)	string {mustBeMember(arg.Mode, ["auto","slice","surface"])} = "auto"
			end

			ni.internal.require("ni.ui.component.Browser", "BIL Neuroimaging UI Toolbox");
			B = ni.ui.component.Browser(parent, 'Collection', this, 'Mode', arg.Mode);
		end

		function B = browse (this, varargin)
			ni.internal.require("ni.ui.BrowserWindow", "BIL Neuroimaging UI Toolbox");
			B = ni.ui.BrowserWindow('CollectionSet', ni.reference.CollectionSet(this), 'Title', "Browse collection", varargin{:});
		end

		function disp (this)
			if numel(this) > 1
				disp(table([this.name]', 'VariableNames', "Collection name"));
			else
				builtin('disp', this);
			end
		end
	end

	methods (Access = private)
		function mapDeleted (this, ~, ~)
			if isvalid(this)
				this.map = this.prMap(isvalid(this.prMap));
			end
		end

		function timeSeriesDeleted (this, ~, ~)
			if isvalid(this)
				this.timeSeries = this.prTimeSeries(isvalid(this.prTimeSeries));
			end
		end

		function labelDeleted (this, ~, ~)
			if isvalid(this)
				this.label = this.prLabel(isvalid(this.prLabel));
			end
		end

		function overlayDeleted (this, ~, ~)
			if isvalid(this)
				this.overlay = this.prOverlay(isvalid(this.prOverlay));
			end
		end
	end

	methods (Access = protected)
		function checkReadOnly (this)
			if this.readOnly
				error('This collection is read-only and cannot be modified.');
			end
		end

		function onAdd (this, data, overlay)
			data = getReference(data);
			[data.surfaceSet] = deal(this);
			for i=1:length(data)
				switch data(i).type
					case ni.types.DatasetType.Map
						if overlay
							this.prOverlay(end+1) = data(i);
						else
							this.prMap(end+1) = data(i);
						end
					case ni.types.DatasetType.Label
						this.prLabel(end+1) = data(i);
					case ni.types.DatasetType.TimeSeries
						this.prTimeSeries(end+1) = data(i);
				end
			end
		end

		function onFlush (this)
			flush(this.map);
			flush(this.label);
			flush(this.timeSeries);
			flush(this.overlay);
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.CapitalizeXmlNodeNames = true;
	classInfo.Property("name").SerializationMode = "attribute";
	classInfo.Property("map").Optional = true;
	classInfo.Property("timeSeries").Optional = true;
	classInfo.Property("label").Optional = true;
	classInfo.Property("overlay").Optional = true;
end
