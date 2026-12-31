classdef Dimension < matlab.mixin.Heterogeneous & mixin.comparable
	properties (GetAccess = public, SetAccess = protected)
		type(1,1)	ni.types.dimensions.DimensionType = ni.types.dimensions.DimensionType.Maps
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		dim(1,1)	double {mustBeInteger, mustBePositive}
	end

	methods
		function dim = get.dim (this)
			dim = computeDim(this);
		end
	end

	methods (Access = public, Static)
		function this = decode (xml)
			xml  = getChildren(xml, "MatrixIndicesMap", "nonempty");
			type = getAttribute(xml, "IndicesMapToDataType", DataType="string");
			dims = getAttribute(xml, "AppliesToMatrixDimension", DataType="number");
			this = cell(size(xml));
			for i=1:numel(xml)
				switch type(i)
					case 'CIFTI_INDEX_TYPE_BRAIN_MODELS'
						dimension = ni.types.dimensions.BrainModel;
					case 'CIFTI_INDEX_TYPE_PARCELS'
						dimension = ni.types.dimensions.Parcels;
					case 'CIFTI_INDEX_TYPE_SERIES'
						dimension = ni.types.dimensions.Series;
					case 'CIFTI_INDEX_TYPE_SCALARS'
						dimension = ni.types.dimensions.Maps;
					case 'CIFTI_INDEX_TYPE_LABELS'
						dimension = ni.types.dimensions.Labels;
					otherwise
						error('cifti:dimension', 'Invalid CIFTI dimension type.');
				end
				dimension = onDecode(dimension, xml(i));
				[this{dims(i)+1}] = deal(dimension);
			end
			this = [this{:}];
		end
	end

	methods (Access = public, Sealed)
		function name = getName (this)
			name = cell(size(this));
			for i=1:numel(this)
				name{i} = onGetName(this(i));
			end
			name = [name{:}];
		end

		function val = encode (this)
			val = cell(size(this));
			for i=1:length(this)
				val{i} = onEncode(this(i));
				val{i}.AppliesToMatrixDimension_XmlAttribute = i-1;
			end
		end

		function disp (this)
			if numel(this) > 1
				disp(table([this.type]', [this.dim]', 'VariableNames', ["Type","Dim"]));
			else
				builtin('disp', this);
			end
		end
	end

	methods (Access = protected, Abstract)
		dim = computeDim (this)
		name = onGetName (this)
		this = onDecode (this, val)
		val = onEncode (this)
	end

	methods (Access = protected, Sealed)
		function e = compareObjects (this, that)
			% Dimensions of different classes have different properties
			e = false(size(this));
			for i=1:numel(this)
				e(i) = strcmp(class(this(i)), class(that(i))) && compareObjects@mixin.comparable(this(i), that(i));
			end
		end

		function [b,c] = uniqueObjects (this, varargin)
			[b,c] = uniqueObjects@mixin.comparable(this, varargin{:});
		end

		function volume = decodeVolume (~, xml)
			vol = getChildren(xml, "Volume", "scalarOrEmpty");
			if isempty(vol)
				volume = ni.space.volume.Volume([64 64 30]);
				return;
			end

			dims = getAttribute(vol, "VolumeDimensions", DataType="string");
			dims = double(split(dims, ","));
			volume = ni.space.volume.Volume(dims);
			mat = getChildValue(vol, "TransformationMatrixVoxelIndicesIJKtoXYZ", DataType="string");
			mat = reshape(double(split(mat)), [4 4])';
			exp = getAttribute(vol, "MeterExponent", DataType="number", DefaultValue=-3);
			mat = (10 ^ exp) .* 1000 .* mat;
			mat = mat * [eye(4,3), [-1 -1 -1 1]'];	% Convert 0-based to 1-based matrix
			volume.matrix = mat .* (10 ^ exp) .* 1000;
		end

		function val = encodeVolume (~, volume)
			mat = volume.matrix;
			mat = mat * [eye(4,3), [1 1 1 1]'];	% Convert 1-based to 0-based matrix
			val.VolumeDimensions_XmlAttribute = join(string(volume.numVoxels), ",");
			val.TransformationMatrixVoxelIndicesIJKtoXYZ.MeterExponent_XmlAttribute = -3;
			val.TransformationMatrixVoxelIndicesIJKtoXYZ.value_XmlTextContent = reshape(mat', 1, 16);
		end

		function [brainStructure, numNodes] = decodeSurfaces (this, xml)
			xml = getChildren(xml, "Surface");
			if isempty(xml)
				brainStructure = ni.types.BrainStructure.empty;
				numNodes = [];
				return;
			end
			brainStructure = getAttribute(xml, "BrainStructure", DataType="string");
			brainStructure = arrayfun(@this.decodeBrainStructure, brainStructure);
			numNodes = getAttribute(xml, "SurfaceNumberOfVertices", DataType="number");
		end

		function val = encodeSurfaces (this, brainStructure, numNodes)
			val = struct([]);
			[brainStructure,idx] = unique(brainStructure);
			for i=1:length(brainStructure)
				val(i).BrainStructure_XmlAttribute = encodeBrainStructure(this, brainStructure(i));
				val(i).SurfaceNumberOfVertices_XmlAttribute = numNodes(idx(i));
			end
		end

		function B = decodeBrainStructure (~, val)
			val = char(val);
			B = ni.types.BrainStructure.get(replace(val(val ~= '_'), 'CIFTISTRUCTURE', ''));
		end

		function val = encodeBrainStructure (~, B)
			val = "CIFTI_STRUCTURE" + upper(regexprep(string(B), '([A-Z])', '_$1'));
		end

		function M = decodeMetadata (~, val)
			M = ni.types.Metadata.decode(val);
		end
	end

	methods (Access = public, Sealed)
		function flag = isMap (this)
			flag = [this.type] == ni.types.dimensions.DimensionType.Maps;
		end

		function flag = isLabel (this)
			flag = [this.type] == ni.types.dimensions.DimensionType.Labels;
		end

		function flag = isTimeSeries (this)
			flag = [this.type] == ni.types.dimensions.DimensionType.Series;
		end

		function flag = isBrainModel (this)
			flag = [this.type] == ni.types.dimensions.DimensionType.BrainModel;
		end

		function flag = isParcel (this)
			flag = [this.type] == ni.types.dimensions.DimensionType.Parcels;
		end
	end
end