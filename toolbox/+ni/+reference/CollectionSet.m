classdef CollectionSet < handle
	properties (Access = public, AbortSet, SetObservable, Dependent)
		collection(1,:)		ni.reference.Collection
	end

	properties (Access = public)
		readOnly(1,1)		logical = false
	end

	properties (Access = private, Transient)
		prCollection		ni.reference.Collection
		collectionListener	event.listener
	end

	events (ListenAccess = public, NotifyAccess = protected)
		CollectionModified
	end

	methods
		function this = CollectionSet (collection)
			if nargin
				this.prCollection = collection;
			end
		end
		
		function collection = get.collection (this)
			collection = this.prCollection;
		end

		function set.collection (this, collection)
			checkReadOnly(this);
			this.collectionListener = [event.listener(collection, 'CollectionModified', @this.collectionModified);
				event.listener(collection, 'ObjectBeingDestroyed', @this.collectionDeleted)];
			this.prCollection = collection;
			notify(this, 'CollectionModified');
		end

		function name = availableVolumeCollections (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			flag = arrayfun(@(x)~isempty(x.volume), this.collection);
			name = string([this.collection(flag).name]);
		end

		function name = availableSurfaceCollections (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			flag = arrayfun(@(x)~isempty(x.surfacePair), this.collection);
			name = string([this.collection(flag).name]);
		end

		function item = availableVolumes (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			item = cell(size(this.prCollection));
			for i=1:length(item)
				item{i} = ni.reference.Item(this.prCollection(i).name, availableVolumes(this.prCollection(i)));
			end
			item = cat(2, item{:});
		end

		function item = availableSurfaces (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			item = cell(size(this.prCollection));
			for i=1:length(item)
				item{i} = ni.reference.Item(this.prCollection(i).name, availableTypes(this.prCollection(i)));
			end
			item = cat(2, item{:});
		end

		function item = availableShapes (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			item = cell(size(this.prCollection));
			for i=1:length(item)
				item{i} = ni.reference.Item(this.prCollection(i).name, availableShapes(this.prCollection(i)));
			end
			item = cat(2, item{:});
		end

		function item = availableLabels (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			item = cell(size(this.prCollection));
			for i=1:length(item)
				item{i} = ni.reference.Item(this.prCollection(i).name, availableLabels(this.prCollection(i)));
			end
			item = cat(2, item{:});
		end

		function item = availableOverlays (this)
			arguments
				this(1,1)	ni.reference.CollectionSet
			end

			item = cell(size(this.prCollection));
			for i=1:length(item)
				item{i} = ni.reference.Item(this.prCollection(i).name, availableOverlays(this.prCollection(i)));
			end
			item = cat(2, item{:});
		end

		function collection = findCollection (this, collection, default)
			arguments
				this(1,1)		ni.reference.CollectionSet
				collection(1,:)	string
				default(1,1)	logical = false
			end

			if isscalar(collection)
				collection = this.prCollection(collection == string([this.prCollection.name]));
				if isempty(collection) && ~isempty(this.prCollection) && default
					collection = this.prCollection(1);
				end
			else
				[ex, idx] = ismember(collection, string([this.prCollection.name]));
				if default && isempty(ex)
					ex = false;
				end
				if all(ex)
					collection = this.prCollection(idx);
				elseif default
					if isempty(this.prCollection)
						collection = ni.reference.Collection.empty;
					else
						idx(~ex) = 1;
						collection = this.prCollection(idx);
					end
				else
					error('Collection "%s" not found.', collection(find(~ex,1)));
				end
			end
		end

		function [volume, collection] = findVolume (this, collectionName, name, default)
			arguments
				this(1,1)			ni.reference.CollectionSet
				collectionName(1,1)	string
				name(1,1)			string
				default(1,1)		logical = false
			end

			collectionDefault = strlength(collectionName) == 0;
			volumeDefault = strlength(name) == 0;

			if collectionDefault && volumeDefault
				volume = searchAnyVolume(this.prCollection);

			elseif collectionDefault
				volume = searchOneVolume(this.prCollection, name);
				if isempty(volume) && default
					volume = searchAnyVolume(this.prCollection);
				end
				
			elseif volumeDefault
				include = collectionName == string([this.prCollection.name]);
				volume = searchAnyVolume(this.prCollection(include));
				if isempty(volume) && default
					volume = searchAnyVolume(this.prCollection(~include));
				end

			else
				include = collectionName == string([this.prCollection.name]);
				volume = searchOneVolume(this.prCollection(include), name);
				if isempty(volume) && default
					volume = searchAnyVolume(this.prCollection(include));
				end
				if isempty(volume) && default
					volume = searchOneVolume(this.prCollection(~include), name);
				end				
				if isempty(volume) && default
					volume = searchAnyVolume(this.prCollection(~include));
				end
			end

			if isempty(volume)
				collection = ni.reference.Collection.empty;
			else
				collection = volume.surfaceSet;
			end

			function volume = searchOneVolume (collection, volumeName)
				volume = ni.reference.dataset.Map.empty;
				for i=1:length(collection)
					volume = findVolume(collection(i), volumeName, false);
					if ~isempty(volume)
						return;
					end
				end				
			end

			function volume = searchAnyVolume (collection)
				volume = ni.reference.dataset.Map.empty;
				for i=1:length(collection)
					volume = findVolume(collection(i), string(missing), true);
					if ~isempty(volume)
						return;
					end
				end				
			end
		end

		function [surfacePair, fiducial, shape, collection] = findSurface (this, collectionName, geometricType, shapeName, default)
			arguments
				this(1,1)			ni.reference.CollectionSet
				collectionName(1,1)	string
				geometricType(1,1)	ni.space.surface.GeometricType
				shapeName(1,1)		string
				default(1,1)		logical = false
			end

			surfacePair = ni.reference.surface.SurfacePair.empty;
			fiducial = surfacePair;
			collection = ni.reference.Collection.empty;

			include = collectionName == string([this.prCollection.name]);

			shape = findShape(this.prCollection(include), shapeName, default);
			if isempty(shape) && (default || strlength(collectionName) == 0)
				shape = findShape(this.prCollection(~include), shapeName, default);
			end
			if isempty(shape)
				return;
			end

			surfacePair = findSurfacePair(shape.surfaceSet, 'geometricType', geometricType, 'scalar', true);
			if isempty(surfacePair) && default && geometricType ~= ni.space.surface.GeometricType.Unknown
				surfacePair = findSurfacePair(shape.surfaceSet, 'geometricType', ni.space.surface.GeometricType.Unknown, 'scalar', true);
			end
			if isempty(surfacePair)
				shape(:) = [];
			else
				fiducial = findSurfacePair(shape.surfaceSet, 'fiducial', true, 'scalar', true);
				collection = shape.surfaceSet;
			end
		end

		function overlay = findOverlay (this, item)
			arguments
				this(1,1)		ni.reference.CollectionSet
				item(1,:)		ni.reference.Item
			end

			overlay = ni.reference.dataset.Map.empty;
			for i=1:length(item)
				C = findCollection(this, item(i).collection);
				if ~isempty(C)
					overlay = [overlay, findOverlay(C, item(i).name)]; %#ok<AGROW>
				end
			end
		end

		function add (this, data, arg)
			arguments
				this(1,1)			ni.reference.CollectionSet
				data(1,:)			{mustBeA(data,["ni.dataset.Dataset","ni.space.surface.Mesh","ni.reference.Collection"])} = ni.dataset.Dataset.empty
				arg.overlay(1,1)	logical	= false
			end

			checkReadOnly(this);
			if isempty(data)
				ni.internal.require("ni.load.ui", "BIL Neuroimaging UI Toolbox");
				data = ni.load.ui;
			end
			if isa(data, 'ni.reference.Collection')
				this.collection = [data, this.collection];
			elseif ~isempty(data)
				ni.internal.require("ni.ui.dialog.importDatasetDialog", "BIL Neuroimaging UI Toolbox");
				ni.ui.dialog.importDatasetDialog(this, data, 'overlay', arg.overlay);
			end
		end

		function B = show (this, parent, arg)
			arguments
				this(1,1)		ni.reference.CollectionSet
				parent			matlab.ui.container.Container {mustBeScalarOrEmpty} = matlab.ui.container.Container.empty
				arg.Mode(1,1)	string {mustBeMember(arg.Mode, ["auto","slice","surface"])} = "auto"
			end

			ni.internal.require("ni.ui.component.Browser", "BIL Neuroimaging UI Toolbox");
			B = ni.ui.component.Browser(parent, 'Collection', this.prCollection, 'Mode', arg.Mode);
		end

		function B = browse (this, varargin)
			ni.internal.require("ni.ui.BrowserWindow", "BIL Neuroimaging UI Toolbox");
			B = ni.ui.BrowserWindow('CollectionSet', this, 'Title', "Browse collections", varargin{:});
		end

		function disp (this)
			Collection = [this.prCollection];
			Collection = [Collection.name]';
			disp(table(Collection));
		end
	end	

	methods (Access = private)
		function collectionModified (this, ~, ~)
			notify(this, 'CollectionModified');
		end

		function collectionDeleted (this, ~, ~)
			if isvalid(this)
				this.collection = this.prCollection(isvalid(this.prCollection));
			end
		end
	end

	methods (Access = protected)
		function checkReadOnly (this)
			if this.readOnly
				error('This collection set is read-only and cannot be modified.');
			end
		end
	end
end