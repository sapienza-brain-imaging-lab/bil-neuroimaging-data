classdef Maps < ni.types.dimensions.Dimension
	properties (Access = public)
		map(1,:)		ni.types.Map
	end
	
	methods
		function this = Maps (varargin)
			this.type = ni.types.dimensions.DimensionType.Maps;
			if nargin
				this.map = ni.types.Map(varargin{:});
			end
		end
	end
	
	methods (Access = protected)
		function dim = computeDim (this)
			dim = length(this.map);
		end
		
		function name = onGetName (this)
			name = [this.map.name];
		end
		
		function this = onDecode (this, xml)
			xml = getChildren(xml, "NamedMap", "nonempty");
			this.map = ni.types.Map(getChildValue(xml, "MapName", DataType="string"));
			for i=1:length(xml)
				this.map(i).metadata = ni.types.Metadata.decode(xml(i));
			end
		end
		
		function val = onEncode (this)
			val.IndicesMapToDataType_XmlAttribute = "CIFTI_INDEX_TYPE_SCALARS";
			for i=1:length(this.map)
				val.NamedMap(i).MapName = this.map(i).name;
				[name, value] = encode(this.map(i).metadata);
				if ~isempty(value)
					val.NamedMap(i).(name) = value;
				end
			end
		end
	end
end
