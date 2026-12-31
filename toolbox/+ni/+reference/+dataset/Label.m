classdef Label < ni.reference.dataset.Dataset
	properties (GetAccess = public, SetAccess = ?io.serializer)
		map(1,:)		string
	end

	properties (Access = public)
		label(1,:)		ni.types.Label = ni.types.Label.empty
	end

	methods
		function this = Label (data, name, arg)
			arguments
				data					{mustBeA(data, ["char","cell","string","ni.dataset.Dataset","ni.image.ImageFile","ni.reference.File"])} = string.empty
				name(1,1)				string = string(missing)
				arg.map(1,:)			string = string.empty
				arg.label(1,:)			ni.types.Label = ni.types.Label.empty
				arg.hasVolumes(1,1)		logical = true
				arg.hasSurfaces(1,1)	logical = false
				arg.hasParcels(1,1)		logical = false
			end

			args = namedargs2cell(rmfield(arg, {'map','label'}));
			this = this@ni.reference.dataset.Dataset(ni.types.DatasetType.Label, data, name, args{:});
			this.scanType = ni.types.ScanType.Anat;
			if ~this.loaded
				this.map = arg.map;
				this.label = arg.label;
			end
		end
	end

	methods (Access = protected)
		function dataset = onLoad (this, dataset)
			if dataset.type ~= ni.types.DatasetType.Label
				rows = ni.types.dimensions.Labels(this.map);
				for i=1:length(rows.map)
					rows.map(i).label = this.label;
				end
				dataset = ni.dataset.Dataset(rows, dataset.space, dataset.data);
			elseif all(cellfun(@isempty, {dataset.rows.map.label}))
				rows = dataset.rows;
				for i=1:length(rows.map)
					rows.map(i).label = this.label;
				end
				this.map = [rows.map.name];
				dataset = ni.dataset.Dataset(rows, dataset.space, dataset.data);
			else
				this.label = unique([dataset.rows.map.label]);
				this.map = [dataset.rows.map.name];
			end
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (serializationInfo)
	serializationInfo.CapitalizeXmlNodeNames = true;
	prop = serializationInfo.Property("map");
	prop.Optional = true;
	prop.Encoder = @mapEncoder;
end

function value = mapEncoder (this, value, ~)
	if isempty(value) || (isscalar(value) && value == this.name)
		value = missing;
	end
end
