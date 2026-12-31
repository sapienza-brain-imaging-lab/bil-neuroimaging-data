classdef Structure < matlab.mixin.Heterogeneous & mixin.comparable
	properties (GetAccess = public, SetAccess = protected)
		type(1,1)	ni.types.structures.StructureType = ni.types.structures.StructureType.Parcel
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		dim(1,1)	double {mustBeInteger, mustBePositive}
	end
	
	properties (Access = public)
		brainStructure(1,1)	ni.types.BrainStructure = ni.types.BrainStructure.Unknown
	end
	
	methods
		function dim = get.dim (this)
			dim = computeDim(this);
		end
	end
	
	methods (Access = public, Sealed)
		function disp (this)
			if numel(this) > 1
				disp(table([this.type]', [this.brainStructure]', [this.dim]', 'VariableNames', ["Type","BrainStructure","Dim"]));
			else
				builtin('disp', this);
			end
		end
		
		function flag = isBrainModel (this)
			flag = [this.type] >= ni.types.structures.StructureType.VoxelSet;
		end
		
		function flag = isParcel (this)
			flag = [this.type] < ni.types.structures.StructureType.VoxelSet;
		end
		
		function xyz = getLocation (this, volume)
			arguments
				this(1,:)		ni.types.structures.Structure
				volume(1,1)		ni.space.volume.Volume
			end
			
			xyz = cell(size(this));
			for i=1:length(this)
				xyz{i} = onGetLocation(this(i), volume);
			end
			xyz = cat(1, xyz{:});
		end
		
		function space = getGeometry (this, volume)
			arguments
				this(1,:)		ni.types.structures.Structure
				volume(1,1)		ni.space.volume.Volume
			end
			
			space(length(this)) = ni.space.NullGeometry(1);
			vol = isBrainModel(this);
			if any(vol)
				vol(vol) = isVolume(this(vol));
			end
			if any(vol)
				volj = find(vol);
				V = subvolume(volume, this(vol).voxelList);
				for i=1:length(volj)
					space(volj(i)) = V(i);
				end
			end
			for i=find(~vol)
				space(i) = onGetGeometry(this(i), volume);
			end
		end
	end
	
	methods (Access = protected, Sealed)
		function eq = compareObjects (this, that)
			eq = compareObjects@mixin.comparable(this, that);
		end
		
		function p = getComparableProperties (this)
			p = fieldnames(this);
		end
	end
	
	methods (Access = protected, Abstract)
		dim = computeDim (this)
		xyz = onGetLocation (this, volume)
	end
	
	methods (Access = protected)
		function space = onGetGeometry (~)
			space = ni.space.NullGeometry(1);
		end
	end
end
