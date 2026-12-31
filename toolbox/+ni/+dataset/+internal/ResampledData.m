classdef ResampledData < data.view.DataView
	properties (GetAccess = public, SetAccess = private)
		sourceDataset
		resampleMethod
	end
	
	properties (Access = private)
		sourceSpace
		destSpace
	end
	
	properties (Access = private, Transient)
		resampledData	= []
	end
	
	methods (Access = protected)
		function this = initialize (this, dataset, destSpace, method)
			arguments
				this			ni.dataset.internal.ResampledData
				dataset(1,1)	ni.dataset.Dataset
				destSpace(1,1)	ni.types.dimensions.BrainModel
				method(1,1)		string {mustBeMember(method, ["nearest","linear","spline"])} = "linear"
			end
			
			assert(dataset.data == this.dataSource, 'You must pass the dataset as the second argument and its data as the first.');
			this.sourceDataset	= dataset;
			this.sourceSpace	= dataset.space;
			if dataset.isLabel
				this.resampleMethod = "nearest";
			else
				this.resampleMethod = method;
			end
			
			this.destSpace		= destSpace;
			this.dim			= [size(this.dataSource,1), destSpace.dim];
			this.readOnly		= true;
			addlistener(this, 'DataChanged', @this.onDataChanged);
		end
		
		function checkSize (~)
		end
		
		function data = getData (this, subs)
			if isempty(this.resampledData)
				performResampling(this);
			end
			data = this.resampledData(subs{:});
		end
	end
	
	methods (Access = private)
		function onDataChanged (this, ~, ~)
			this.resampledData = [];
		end
		
		function performResampling (this)
			this.resampledData = NaN(size(this));
			
			srcVol	= isVolume(this.sourceSpace.structure);
			destVol = isVolume(this.destSpace.structure);

			% Resample source volumes to destination volumes
			if any(destVol) && any(srcVol)
				resampleVolume(this, srcVol, destVol);
			end
			
			% Loop over destination surfaces
			for i=find(~destVol)
				% Find corresponding source surface
				j = find(~srcVol & ...
					[this.sourceSpace.structure.brainStructure] == this.destSpace.structure(i).brainStructure);
				if ~isempty(j)
					numNodes = [this.sourceSpace.structure(j).numNodes];
					j = j(find(numNodes == this.destSpace.structure(i).numNodes, 1));
					if isempty(j)
						if any(srcVol) && ~isLabel(this.sourceDataset)
							result = "values are taken from the volume";
						else
							result = "the map will be empty";
						end
						warning('ni:dataset:resample', 'Cannot resample %s from a surface with %d nodes to a surface with %d nodes: %s.', ...
							this.destSpace.structure(i).brainStructure, numNodes(1), this.destSpace.structure(i).numNodes, result);
					end
				end
			
				if isempty(j)
					% Resample source volumes to destination surface
					if any(srcVol) && ~isLabel(this.sourceDataset)
						resampleVolume(this, srcVol, i);
					end
				else
					% Resample source surfaces to destination surfaces
					resampleSurface(this, j, i);
				end
			end
		end

		function resampleVolume (this, srcVol, destVol)
			srcIdx	= indices(this.sourceSpace, srcVol);
			smapIdx	= [this.sourceSpace.structure(srcVol).voxelList];
			srcMsk	= this.sourceDataset.mask(srcIdx);
			srcIdx	= srcIdx(srcMsk);
			smapIdx	= smapIdx(srcMsk);
			destIdx = indices(this.destSpace, destVol);

			if all(isVolume(this.destSpace.structure(destVol))) && this.sourceSpace.volume == this.destSpace.volume
				dmapIdx = [this.destSpace.structure(destVol).voxelList];

				srcData = NaN(size(this.resampledData,1), this.sourceSpace.volume.numNodes);
				srcData(:, smapIdx) = this.dataSource(:, srcIdx);
				this.resampledData(:, destIdx) = srcData(:, dmapIdx);
			else
				destXyz = getLocation(this.destSpace, destVol);
				destXyz = applyInverse(this.sourceSpace.volume, destXyz);

				srcData = NaN(this.sourceSpace.volume.numVoxels);
				for i=1:size(this.resampledData,1)
					srcData(smapIdx) = this.dataSource(i, srcIdx);
					this.resampledData(i, destIdx) = interpn(srcData, destXyz(:,1), destXyz(:,2), destXyz(:,3), this.resampleMethod, NaN);
				end
			end
		end
		
		function resampleSurface (this, src, dest)
			srcIdx	= indices(this.sourceSpace, src);
			smapIdx	= this.sourceSpace.structure(src).nodeList;
			srcMsk	= this.sourceDataset.mask(srcIdx);
			srcIdx	= srcIdx(srcMsk);
			smapIdx	= smapIdx(srcMsk);
			destIdx	= indices(this.destSpace, dest);
			dmapIdx = this.destSpace.structure(dest).nodeList;

			srcData = NaN(size(this.resampledData,1), this.sourceSpace.structure(src).numNodes);
			srcData(:, smapIdx) = this.dataSource(:, srcIdx);
			this.resampledData(:, destIdx) = srcData(:, dmapIdx);
		end
	end
end
