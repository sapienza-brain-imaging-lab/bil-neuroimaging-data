classdef (Abstract) NodeList
	properties (GetAccess = public, SetAccess = immutable)
		numNodes(1,1)	double {mustBeInteger, mustBeNonnegative}
		density(1,1)	ni.space.surface.MeshDensity
	end
	
	properties (Access = public, Dependent)
		nodeList(1,:)	double {mustBeInteger, mustBePositive}
	end

	properties (Access = public)
		surfaceSet(1,1)	ni.reference.surface.SurfaceSet
	end
	
	properties (Access = private)
		prNodeList
	end
	
	methods
		function this = NodeList (numNodes)
			this.numNodes = numNodes;
			if any(this.numNodes == double(ni.space.surface.MeshDensity.standard))
				this.density = ni.space.surface.MeshDensity.get(this.numNodes);
			else
				this.density = ni.space.surface.MeshDensity.Custom;
			end
			this.surfaceSet = ni.reference.surface.SurfaceSet;
		end
		
		function nodeList = get.nodeList (this)
			nodeList = this.prNodeList;
		end

		function this = set.nodeList (this, nodeList)
			if isempty(nodeList)
				error('cifti:parcel', 'Node lists can not be empty.');
			end
			mustBeLessThanOrEqual(nodeList, this.numNodes);
			this.prNodeList = nodeList;
		end

		function mesh = findSurface (this, fiducial)
			arguments
				this(1,1)		ni.types.structures.NodeList
				fiducial(1,1)	logical = false
			end

			mesh = findSurface(this.surfaceSet, 'numNodes', this.numNodes, 'brainStructure', this.brainStructure, 'fiducial', fiducial, 'scalar', true, 'mesh', true); %#ok<MCNPN>
		end
	end

	methods (Access = protected)
		function xyz = onGetLocation (this, ~)
			mesh = findSurface(this, true);
			if isempty(mesh)
				xyz = NaN(length(this.nodeList), 3);
			else
				xyz = getLocation(mesh, this.nodeList);
			end
		end
	end
end