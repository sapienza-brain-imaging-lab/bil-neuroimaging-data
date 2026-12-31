classdef (HandleCompatible) GiftiHeader
	properties (Access = public, AbortSet)
		intent(1,1)				ni.image.Intent = ni.image.IntentType.NONE
		metadata(1,1)			ni.types.Metadata
		transform(1,:)			ni.space.volume.AffineTransform
		encoding(1,1)			string {mustBeMember(encoding, ["ASCII", "Base64Binary", "GZipBase64Binary", "ExternalFileBinary"])} = "GZipBase64Binary"
		transposed(1,1)			logical = true
		endianness(1,1)			io.constants.Endianness = io.constants.Endianness.Default
		externalFileName(1,1)	string = ""
		externalFileOffset(1,1)	double {mustBeInteger, mustBeFinite, mustBeNonnegative}	= 0
	end
	
	properties (Access = private)
		dim(1,:)				double {mustBeInteger, mustBePositive} = [1 1]
		encodedData
		path
	end
	
	methods (Access = ?ni.image.gifti.GiftiMatrix)
		function this = decode (this, xml)
			intentCode	= getAttribute(xml, "Intent", DataType="string");
			this.intent	= extractAfter(intentCode{1}, 13);
			this		= decodeMetadata(this, xml);
			
			order = getAttribute(xml, "ArrayIndexingOrder", DataType="string", DefaultValue="RowMajorOrder");
			if order == "RowMajorOrder"
				this.transposed = true;
			elseif order == "ColumnMajorOrder"
				this.transposed = false;
			else
				error('ni:gifti:order', 'Invalid ArrayIndexingOrder attribute.');
			end
			
			endian = getAttribute(xml, "Endian", DataType="string");
			if endian == "LittleEndian"
				this.endianness = io.constants.Endianness.L;
			elseif endian == "BigEndian"
				this.endianness = io.constants.Endianness.B;
			else
				this.endianness = io.constants.Endianness.Default;
				%error('ni:gifti:endian', 'Invalid Endian attribute.');
			end
			
			this.encoding = getAttribute(xml, "Encoding", DataType="string");
			switch this.encoding
				case "ExternalFileBinary"
					this.externalFileName	= getAttribute(xml, "ExternalFileName", DataType="string");
					this.externalFileOffset	= getAttribute(xml, "ExternalFileOffset", DataType="number");
				otherwise
			end
		end
		
		function S = encode (this)
			[name, val] = encodeMetadata(this);
			if ~isempty(val)
				S.(name) = val;
			end
			if this.intent.code == ni.image.IntentType.POINTSET
				[name, val] = encodeSpace(this.transform);
				S.(name) = val;
			end
			
			S.Encoding_XmlAttribute = this.encoding;
			S.Intent_XmlAttribute	= "NIFTI_INTENT_" + string(this.intent.code);
			if this.transposed
				S.ArrayIndexingOrder_XmlAttribute = 'RowMajorOrder';
			else
				S.ArrayIndexingOrder_XmlAttribute = 'ColumnMajorOrder';
			end
			if this.endianness == io.constants.Endianness.B
				S.Endian_XmlAttribute = 'BigEndian';
			else
				S.Endian_XmlAttribute = 'LittleEndian';
			end
			
			if this.encoding == "ExternalFileBinary"
				S.ExternalFileName_XmlAttribute   = this.externalFileName;
				S.ExternalFileOffset_XmlAttribute = this.externalFileOffset;
			end
		end
	end
	
	methods (Access = private)
		function this = decodeMetadata (this, xml)
			m = ni.types.Metadata.decode(xml);
			
			t = get(m, 'Date', NaT);
			if isstring(t)
				try
					m.Date = datetime(t);
				catch
					m.Date = NaT;
				end
				m.Date.Format = 'yyyy-MM-dd''T''HH:mm:ss';
			end
			
			intentP = [get(m, 'Intent_p1', []), ...
				get(m, 'Intent_p2', []), ...
				get(m, 'Intent_p3', [])];
			if length(intentP) == length(this.intent.code.parameter)
				this.intent = setParameters(this.intent, intentP);
			end
			m = remove(m, {'Intent_p1', 'Intent_p2', 'Intent_p3'});
			
			if this.intent.code == ni.image.IntentType.POINTSET
				this.transform = decodeSpace(xml);
				if isfield(m, 'AnatomicalStructurePrimary')
					m.brainStructure = ni.types.BrainStructure(m.AnatomicalStructurePrimary);
					m = remove(m, {'AnatomicalStructurePrimary'});
				end
				if isfield(m, 'GeometricType')
					m.geometricType = ni.space.surface.GeometricType(m.GeometricType);
					m = remove(m, {'GeometricType'});
				else
					m.geometricType = ni.space.surface.GeometricType.Unknown;
				end
				if isfield(m, 'AnatomicalStructureSecondary')
					if any(m.geometricType == [ni.space.surface.GeometricType.Anatomical, ni.space.surface.GeometricType.Unknown])
						m.geometricType = ni.space.surface.GeometricType(m.AnatomicalStructureSecondary);
					end
					m = remove(m, {'AnatomicalStructureSecondary'});
				end
			elseif this.intent.code == ni.image.IntentType.TRIANGLE
				if isfield(m, 'TopologicalType')
					m.topologicalType = ni.space.surface.TopologicalType(m.TopologicalType);
					m = remove(m, {'TopologicalType'});
				end
			end
			this.metadata = m;
		end
		
		function [name, value] = encodeMetadata (this)
			m = this.metadata;
			val = getParameters(this.intent);
			for i=1:length(val)
				m = set(m, "Intent_p" + i, val(i));
			end
			if isfield(m, 'Date')
				m.Date = string(m.Date);
			end
			if this.intent.code == ni.image.IntentType.POINTSET
				if isfield(m, 'brainStructure') && isa(m.brainStructure, 'ni.types.BrainStructure')
					m.AnatomicalStructurePrimary = string(m.brainStructure);
				end
				if isfield(m, 'geometricType') && isa(m.geometricType, 'ni.space.surface.GeometricType')
					if any(m.geometricType == [ni.space.surface.GeometricType.GrayWhite, ni.space.surface.GeometricType.Pial, ni.space.surface.GeometricType.MidThickness])
						m.AnatomicalStructureSecondary = string(m.geometricType);
					elseif m.geometricType ~= ni.space.surface.GeometricType.Unknown
						m.GeometricType = string(m.geometricType);
					end
				end
			elseif this.intent.code == ni.image.IntentType.TRIANGLE
				if isfield(m, 'topologicalType') && isa(m.topologicalType, 'ni.space.surface.TopologicalType')
					m.TopologicalType = string(m.topologicalType);
				end
			end
			
			m = remove(m, {'brainStructure', 'geometricType', 'topologicalType'});
			[name, value] = encode(m);
		end
	end
end

function s = decodeSpace (xml)
	xml = getChildren(xml, "CoordinateSystemTransformMatrix");
	initialDataSpace	= getChildValue(xml, "DataSpace", DataType="string");
	finalDataSpace		= getChildValue(xml, "TransformedSpace", DataType="string");
	matrix				= getChildValue(xml, "MatrixData", DataType="string");
	s = repmat(ni.space.volume.AffineTransform, size(matrix));
	for i=1:length(s)
		s(i).initialDataSpace	= convertSpaceCode(initialDataSpace(i));
		s(i).finalDataSpace		= convertSpaceCode(finalDataSpace(i));
		s(i).matrix				= reshape(double(split(matrix(i))), 4, 4)';
	end
	
	function val = convertSpaceCode (str)
		switch str
			case 'NIFTI_XFORM_SCANNER_ANAT'
				val = ni.types.DataSpace.Scanner;
			case 'NIFTI_XFORM_ALIGNED_ANAT'
				val = ni.types.DataSpace.Aligned;
			case 'NIFTI_XFORM_TALAIRACH'
				val = ni.types.DataSpace.Talairach;
			case 'NIFTI_XFORM_MNI_152'
				val = ni.types.DataSpace.Mni152;
			otherwise
				val = ni.types.DataSpace.Unknown;
		end
	end
end

function [name, val] = encodeSpace (s)
	name = "CoordinateSystemTransformMatrix";
	if isempty(s)
		val = [];
	else
		val  = struct( ...
			'DataSpace',			arrayfun(@(x)convertSpaceCode(x.initialDataSpace), s, 'UniformOutput', false), ...
			'TransformedSpace',		arrayfun(@(x)convertSpaceCode(x.finalDataSpace), s, 'UniformOutput', false), ...
			'MatrixData',			cellfun(@getMatrix, {s.matrix}, 'UniformOutput', false));
	end
	
	function str = convertSpaceCode (val)
		switch val
			case ni.types.DataSpace.Scanner
				str = 'NIFTI_XFORM_SCANNER_ANAT';
			case ni.types.DataSpace.Aligned
				str = 'NIFTI_XFORM_ALIGNED_ANAT';
			case ni.types.DataSpace.Talairach
				str = 'NIFTI_XFORM_TALAIRACH';
			case ni.types.DataSpace.Mni152
				str = 'NIFTI_XFORM_MNI_152';
			otherwise
				str = 'NIFTI_XFORM_UNKNOWN';
		end
	end
	
	function m = getMatrix (m)
		m = m';
		m = join(string(m(:)'), " ");
	end
end
