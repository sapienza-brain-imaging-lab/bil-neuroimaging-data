classdef Parcels < ni.types.dimensions.Spatial
	properties (Access = public)
		parcel(1,:)		ni.types.structures.Parcel
	end

	methods
		function this = Parcels (parcel)
			this.type = ni.types.dimensions.DimensionType.Parcels;
			if nargin
				this.parcel = parcel;
			end
		end
	end

	methods (Access = protected)
		function dim = computeDim (this)
			dim = length(this.parcel);
		end

		function name = onGetName (this)
			name = [this.parcel.name];
		end

		function xyz = onGetLocation (this, idx)
			xyz = getLocation(this.parcel(idx), this.volume);
		end

		function geom = onGetGeometry (this)
			geom = getGeometry(this.parcel, this.volume);
		end

		function structure = filterStructures (this, structure)
			if ischar(structure) || iscell(structure) || isstring(structure)
				structure = string(structure);
				[ex, idx] = ismember(structure, string([this.parcel.name]));
				if ~all(ex)
					error('The specified structure(s) do not exist.');
				end
				structure = false(size(this.parcel));
				structure(idx) = true;
			elseif isa(structure, 'ni.types.BrainStructure')
				error('The specified structure(s) do not exist.');
			else
				structure = index2logical(structure, length(this.parcel));
			end
		end

		function this = onDecode (this, xml)
			this.volume = decodeVolume(this, xml);
			[brainStructure, numNodes] = decodeSurfaces(this, xml);
			xml = getChildren(xml, "Parcel", "nonempty");
			name = getAttribute(xml, "Name", DataType="string");
			for i=1:length(xml)
				vert = getChildren(xml(i), "Vertices", "scalarOrEmpty");
				if isempty(vert)
					this.parcel(i) = ni.types.structures.Parcel(name(i));
				else
					structure = decodeBrainStructure(this, getAttribute(vert, "BrainStructure", DataType="string"));
					j = brainStructure == structure;
					if ~any(j)
						error("No Surface element found for brain structure %s.", structure);
					end
					this.parcel(i) = ni.types.structures.Parcel(name(i), numNodes(j));
					this.parcel(i).brainStructure = structure;
					this.parcel(i).nodeList = double(split(getValue(vert, "string"))) + 1;
				end

				ijk = getChildren(xml(i), "VoxelIndicesIJK", "scalarOrEmpty");
				if ~isempty(ijk)
					ijk = getValue(ijk, "string");
					voxelList = reshape(double(split(ijk)), 3, []) + 1;
					this.parcel(i).voxelList = sub2ind(this.volume.numVoxels, voxelList(1,:), voxelList(2,:), voxelList(3,:));
				end
			end
		end

		function val = onEncode (this)
			val.IndicesMapToDataType_XmlAttribute = "CIFTI_INDEX_TYPE_PARCELS";
			val.Parcel = cell(size(this.parcel));
			numNodes = zeros(size(this.parcel));
			hasSurface = isSurface(this.parcel);
			for i=1:length(this.parcel)
				val.Parcel{i}.Name_XmlAttribute = this.parcel(i).name;
				if isVolume(this.parcel(i))
					if ~isfield(val, 'Volume')
						val.Volume = encodeVolume(this, this.volume);
					end
					[x,y,z] = ind2sub(this.volume.numVoxels, this.parcel(i).voxelList);
					xyz = [x;y;z] - 1;
					val.Parcel{i}.VoxelIndicesIJK = join(string(xyz(:)'), " ");
				end
				if hasSurface(i)
					val.Parcel{i}.Vertices.BrainStructure_XmlAttribute = encodeBrainStructure(this, this.parcel(i).brainStructure);
					val.Parcel{i}.Vertices.value_XmlTextContent = join(string(this.parcel(i).nodeList - 1), " ");
					numNodes(i) = this.parcel(i).numNodes;
				end
			end
			if any(hasSurface)
				val.Surface = encodeSurfaces(this, [this.parcel(hasSurface).brainStructure], numNodes(hasSurface));
			end
		end
	end
end

function mask = index2logical (mask, dim)
	if isempty(mask)
		mask = true(1, dim);
	elseif islogical(mask)
		assert(length(mask) == dim, "Array dimension mismatch.");
	else
		mustBeInteger(mask);
		mustBePositive(mask);
		mustBeLessThanOrEqual(mask, dim);
		idx = false(1, dim);
		idx(mask) = true;
		mask = idx;
	end
end


