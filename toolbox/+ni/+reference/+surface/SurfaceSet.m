classdef SurfaceSet < matlab.mixin.Copyable & matlab.mixin.Heterogeneous
	properties (Access = public, SetObservable, Dependent)
		surfacePair(1,:)	ni.reference.surface.SurfacePair
		surface(1,:)		ni.reference.surface.Surface
	end

	properties (Access = public)
		readOnly(1,1)		logical = false
	end

	properties (Access = private)
		prSurfacePair	ni.reference.surface.SurfacePair
		prSurface		ni.reference.surface.Surface
	end

	events (ListenAccess = public, NotifyAccess = protected)
		SurfaceSetModified
	end

	methods
		function this = SurfaceSet (surface)
			if nargin
				add(this, surface);
			end
		end

		function surfacePair = get.surfacePair (this)
			surfacePair = this.prSurfacePair;
		end

		function set.surfacePair (this, surfacePair)
			checkReadOnly(this);
			this.prSurfacePair = unique(surfacePair, 'stable');
			notify(this, 'SurfaceSetModified');
		end

		function surface = get.surface (this)
			surface = [this.prSurfacePair.leftHemisphere; this.prSurfacePair.rightHemisphere];
			surface = [surface(:)', this.prSurface];
			surface = unique(surface, 'stable');
		end

		function set.surface (this, surface)
			checkReadOnly(this);
			this.prSurface = unique(surface, 'stable');

			% Make pairs
			if ~isempty(this.prSurface)
				b = [this.prSurface.brainStructure];
				[~,~,j] = unique([string([b.structure]); string([this.prSurface.numNodes]); string([this.prSurface.geometricType])]', 'rows', 'stable');
				k = accumarray(j,1);
				for i=find(k'==2)
					S = this.prSurface(i==j);
					this.prSurfacePair(end+1) = ni.reference.surface.SurfacePair(S([S.brainStructure] == ni.types.BrainStructure.CortexLeft), ...
						S([S.brainStructure] == ni.types.BrainStructure.CortexRight), ...
						S(1).name);
				end
				this.prSurfacePair = unique(this.prSurfacePair, 'stable');
			end

			notify(this, 'SurfaceSetModified');
		end
	end

	methods (Access = public, Sealed)
		function add (this, surface, arg)
			arguments
				this(1,:)			ni.reference.surface.SurfaceSet
				surface(1,:)		{mustBeA(surface, ["ni.types.Surface","ni.reference.surface.SurfacePair","ni.types.Dataset"])}
				arg.overlay(1,1)	logical = false
			end

			checkReadOnly(this);
			if isa(surface, 'ni.reference.surface.SurfacePair')
				for i=1:length(this)
					this(i).surfacePair = [this(i).prSurfacePair, surface];
				end
			elseif isa(surface, 'ni.types.Surface')
				surface = getReference(surface);
				for i=1:length(this)
					this(i).surface = [this(i).prSurface, surface];
				end
			elseif ~isempty(surface)
				data = surface;
				surfaceSet = [data.surfaceSet];
				surface = unique([surfaceSet.surface]);
				pair = unique([surfaceSet.surfacePair]);
				for i=1:length(this)
					onAdd(this(i), data, arg.overlay);
					this(i).prSurfacePair = unique([this(i).prSurfacePair, pair], 'stable');
					this(i).surface = [this(i).prSurface, surface];
				end
			end
		end

		function S = findSurface (this, arg)
			arguments
				this(1,:)				ni.reference.surface.SurfaceSet
				arg.numNodes(1,1)		double {mustBeInteger, mustBePositive}
				arg.brainStructure(1,1)	ni.types.BrainStructure
				arg.geometricType(1,1)	ni.space.surface.GeometricType
				arg.fiducial(1,1)		logical = false
				arg.scalar(1,1)			logical = false
				arg.mesh(1,1)			logical = true
			end

			S = unique([this.surface]);
			if isempty(S)
				S = ni.reference.surface.Surface.empty;
				return;
			end
			if isfield(arg, 'numNodes')
				S = S([S.numNodes] == arg.numNodes);
			end
			if isfield(arg, 'brainStructure')
				S = S([S.brainStructure] == arg.brainStructure);
			end
			if isfield(arg, 'geometricType')
				S = S([S.geometricType] == arg.geometricType);
				if length(S) > 1 && arg.scalar
					S = S(1);
				end
			end
			if length(S) > 1 && arg.scalar
				j = find([S.geometricType] == ni.space.surface.GeometricType.MidThickness, 1);
				if ~isempty(j)
					S = S(j);
				else
					j = find([S.geometricType] == ni.space.surface.GeometricType.White, 1);
					if ~isempty(j)
						S = S(j);
					else
						j = find(isFiducial([S.geometricType]), 1);
						if ~isempty(j) || arg.fiducial
							S = S(j);
						else
							S = S(1);
						end
					end
				end
			elseif arg.fiducial
				S = S(isFiducial([S.geometricType]));
			end
			if arg.mesh
				S = getSurface(S);
			end
		end

		function S = findSurfacePair (this, arg)
			arguments
				this(1,:)				ni.reference.surface.SurfaceSet
				arg.numNodes(1,1)		double {mustBeInteger, mustBePositive}
				arg.geometricType(1,1)	ni.space.surface.GeometricType
				arg.fiducial(1,1)		logical = false
				arg.scalar(1,1)			logical = false
			end

			S = unique([this.surfacePair]);
			if isempty(S)
				S = ni.reference.surface.SurfacePair.empty;
				return;
			end
			L = [S.leftHemisphere];
			if isfield(arg, 'numNodes')
				j = [L.numNodes] == arg.numNodes;
				S = S(j);
				L = L(j);
			end
			if isfield(arg, 'geometricType') && arg.geometricType ~= ni.space.surface.GeometricType.Unknown
				j = [L.geometricType] == arg.geometricType;
				S = S(j);
				L = L(j);
				if length(S) > 1 && arg.scalar
					S = S(1);
				end
			end
			if length(S) > 1 && arg.scalar
				j = find([L.geometricType] == ni.space.surface.GeometricType.MidThickness, 1);
				if ~isempty(j)
					S = S(j);
				else
					j = find([L.geometricType] == ni.space.surface.GeometricType.White, 1);
					if ~isempty(j)
						S = S(j);
					else
						j = find(isFiducial([L.geometricType]), 1);
						if ~isempty(j) || arg.fiducial
							S = S(j);
						else
							S = S(1);
						end
					end
				end
			elseif arg.fiducial
				S = S(isFiducial([L.geometricType]));
			end
		end

		function type = availableTypes (this)
			S = [this.surface];
			if isempty(S)
				type = ni.space.surface.GeometricType.empty;
			else
				type = unique([S.geometricType]);
			end
		end

		function str = availableStructures (this)
			S = [this.surface];
			if isempty(S)
				str = ni.types.BrainStructure.empty;
			else
				str = unique([S.brainStructure]);
			end
		end
	end

	methods (Access = protected)
		function checkReadOnly (this)
			if any([this.readOnly])
				error('This surface set is read-only and cannot be modified.');
			end
		end

		function onAdd (~, ~, ~)
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.CapitalizeXmlNodeNames = true;
	classInfo.Property("readOnly").SerializationMode = "attribute";
	classInfo.Property("surface").Optional = true;
	classInfo.Property("surfacePair").Optional = true;
end
