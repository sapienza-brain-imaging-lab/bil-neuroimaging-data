classdef Map < ni.reference.dataset.Dataset
	properties (GetAccess = public, SetAccess = ?io.serializer)
		map(1,:)		string
	end
	
	properties (Access = private)
		mapSet = false
	end
	
	methods
		function this = Map (data, name, arg)
			arguments
				data					{mustBeA(data, ["char","cell","string","ni.dataset.Dataset","ni.image.ImageFile","ni.reference.File"])} = string.empty
				name(1,1)				string = string(missing)
				arg.map(1,:)			string = string.empty
				arg.scanType(1,1)		ni.types.ScanType = ni.types.ScanType.Unknown
				arg.hasVolumes(1,1)		logical = true
				arg.hasSurfaces(1,1)	logical = false
				arg.hasParcels(1,1)		logical = false
			end
			
			args = namedargs2cell(rmfield(arg, 'map'));
			this = this@ni.reference.dataset.Dataset(ni.types.DatasetType.Map, data, name, args{:});
			if ~isempty(arg.map)
				if this.loaded
					D = getDataset(this);
					assert(length(arg.map) == D.dim(1), 'Matrix dimensions must agree.');
				end
				this.map = arg.map;
				this.mapSet = true;
			end
		end
	end
	
	methods (Access = protected)
		function dataset = onLoad (this, dataset)
			if ~this.mapSet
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
