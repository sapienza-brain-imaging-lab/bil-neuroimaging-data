classdef Parcel < ni.types.structures.Structure & ni.types.structures.NodeList & ni.types.structures.VoxelList
	properties (Access = public)
		name(1,1)	string
	end

	methods
		function this = Parcel (name, numNodes)
			arguments
				name(1,:)		string
				numNodes(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
			end

			this = this@ni.types.structures.NodeList(numNodes);			
			this.type = ni.types.structures.StructureType.Parcel;
			if isempty(name)
				this(:) = [];
			else
				this.name = name(1);
				if ~isscalar(name)
					this = repmat(this, size(name));
					for i=2:numel(name)
						this(i).name = name(i);
					end
				end
			end
		end
	end
	
	methods (Access = public, Sealed)
		function flag = isVolume (this)
			flag = arrayfun(@(x)~isempty(x.voxelList), this);
		end
		
		function flag = isSurface (this)
			flag = arrayfun(@(x)~isempty(x.nodeList), this);
		end
	end

	methods (Access = protected)
		function dim = computeDim (~)
			dim = 1;
		end
		
		function space = onGetGeometry (this, volume)
			xyz = onGetLocation(this, volume);
			space = ni.space.NullGeometry(xyz(1,:));
		end

		function xyz = onGetLocation (this, volume)
			if ~isempty(this.voxelList)
				xyz = onGetLocation@ni.types.structures.VoxelList(this, volume);
			elseif ~isempty(this.nodeList)
				xyz = onGetLocation@ni.types.structures.NodeList(this, volume);
			else
				xyz = NaN(1,3);
			end
			xyz = xyz(1,:);
		end
	end
end
