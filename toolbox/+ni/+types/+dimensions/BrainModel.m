classdef BrainModel < ni.types.dimensions.Spatial
	properties (Access = public)
		structure(1,:)	ni.types.structures.BrainModel
	end
	
	methods
		function this = BrainModel
			this.type = ni.types.dimensions.DimensionType.BrainModel;
		end
		
		function flag = hasVolumes (this)
			flag = arrayfun(@(x)any([x.structure.type] == ni.types.structures.StructureType.VoxelSet), this);
		end
		
		function flag = hasSurfaces (this)
			flag = arrayfun(@(x)any([x.structure.type] == ni.types.structures.StructureType.NodeSet), this);
		end
	end
	
	methods (Access = protected)
		function dim = computeDim (this)
			dim = sum([this.structure.dim]);
		end
		
		function name = onGetName (this)
			name = string([this.structure.brainStructure]);
			name = arrayfun(@(x,y)repmat(x,1,y), name, [this.structure.dim], 'UniformOutput', false);
			name = [name{:}];
		end
		
		function xyz = onGetLocation (this, idx)
			xyz = getLocation(this.structure(idx), this.volume);
		end
		
		function geo = onGetGeometry (this)
			geo = getGeometry(this.structure, this.volume);
		end
		
		function structure = filterStructures (this, structure)
			if ischar(structure) || iscell(structure) || isstring(structure)
				structure = ni.types.BrainStructure(string(structure));
			end
			if isa(structure, 'ni.types.BrainStructure')
				[ex, idx] = ismember(structure, [this.structure.brainStructure]);
				if ~all(ex)
					error('The specified structure(s) do not exist.');
				end
				structure = false(size(this.structure));
				structure(idx) = true;
			else
				structure = index2logical(structure, length(this.structure));
			end
		end
		
		function this = onDecode (this, xml)
			this.volume = decodeVolume(this, xml);
			xml = getChildren(xml, "BrainModel", "nonempty");
			type = getAttribute(xml, "ModelType", DataType="string");
			offset = getAttribute(xml, "IndexOffset", DataType="number");
			count = getAttribute(xml, "IndexCount", DataType="number");
			structName = getAttribute(xml, "BrainStructure", DataType="string");
			for i=1:length(xml)
				switch type(i)
					case 'CIFTI_MODEL_TYPE_VOXELS'
						this.structure(i) = ni.types.structures.VoxelSet;
						str = getChildValue(xml(i), "VoxelIndicesIJK", DataType="string");
						voxelList = reshape(double(split(str)), 3, []) + 1;
						this.structure(i).voxelList = sub2ind(this.volume.numVoxels, voxelList(1,:), voxelList(2,:), voxelList(3,:));
						assert(length(this.structure(i).voxelList) == count(i));
					case 'CIFTI_MODEL_TYPE_SURFACE'
						numNodes = getAttribute(xml(i), "SurfaceNumberOfVertices", DataType="number");
						if ismissing(numNodes)
							numNodes = getAttribute(xml(i), "SurfaceNumberOfNodes", DataType="number");	% CIFTI 1
						end
						this.structure(i) = ni.types.structures.NodeSet(numNodes);
						try
							str = getChildValue(xml(i), "VertexIndices", DataType="string");
							this.structure(i).nodeList = double(split(str)) + 1;
						catch
							this.structure(i).nodeList = 1:numNodes;
						end
						assert(length(this.structure(i).nodeList) == count(i));
					otherwise
						error("Invalid 'ModelType' in 'BrainModel' element.");
				end
				this.structure(i).brainStructure = decodeBrainStructure(this, structName(i));
			end
			index = [offset + 1, count];
			[index,j] = sortrows(index);
			this.structure = this.structure(j);
			assert(all(index(1:end-1,1) + index(1:end-1,2) == index(2:end,1)));
		end
		
		function val = onEncode (this)
			val.IndicesMapToDataType_XmlAttribute = "CIFTI_INDEX_TYPE_BRAIN_MODELS";
			val.Volume = encodeVolume(this, this.volume);
			val.BrainModel = cell(size(this.structure));
			startIndex = 0;
			for i=1:length(this.structure)
				switch this.structure(i).type
					case ni.types.structures.StructureType.VoxelSet
						val.BrainModel{i}.ModelType_XmlAttribute = 'CIFTI_MODEL_TYPE_VOXELS';
						val.BrainModel{i}.IndexCount_XmlAttribute = length(this.structure(i).voxelList);
						[x,y,z] = ind2sub(this.volume.numVoxels, this.structure(i).voxelList);
						xyz = [x;y;z] - 1;
						val.BrainModel{i}.VoxelIndicesIJK = join(string(xyz(:)'), " ");
					case ni.types.structures.StructureType.NodeSet
						val.BrainModel{i}.ModelType_XmlAttribute = 'CIFTI_MODEL_TYPE_SURFACE';
						val.BrainModel{i}.IndexCount_XmlAttribute = length(this.structure(i).nodeList);
						val.BrainModel{i}.SurfaceNumberOfVertices_XmlAttribute = this.structure(i).numNodes;
						val.BrainModel{i}.VertexIndices = join(string(this.structure(i).nodeList - 1), " ");
				end
				val.BrainModel{i}.IndexOffset_XmlAttribute = startIndex;
				val.BrainModel{i}.BrainStructure_XmlAttribute = encodeBrainStructure(this, this.structure(i).brainStructure);
				startIndex = startIndex + val.BrainModel{i}.IndexCount_XmlAttribute;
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


